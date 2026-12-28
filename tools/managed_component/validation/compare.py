# Copyright 2026 Espressif Systems (Shanghai) PTE LTD
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

"""Compare native SDK and managed-component application outputs locally."""

import json
import os
from pathlib import Path
import re
import sys

from utils.execution import CodegenError, run


def generated_headers(build: Path, expected: list[str], *, complete: bool = True):
    roots = [
        path
        for path in build.glob("esp-idf/*/gen/include")
        if (
            all((path / header).is_file() for header in expected)
            if complete
            else any((path / header).is_file() for header in expected)
        )
    ]
    if len(roots) != 1:
        raise CodegenError(
            f"Expected one complete generated include tree in {build}, found {roots}"
        )
    return roots[0]


def strong_symbols(elf: Path, nm: str):
    # Use ELF types: nm's address-section letters also classify linker layout
    # labels as code/data. Those NOTYPE labels can vary solely with layout.
    symbols = set()
    for line in run(
        [nm, "--extern-only", "--defined-only", "--format=sysv", str(elf)]
    ).splitlines():
        parts = [part.strip() for part in line.split("|")]
        if (
            len(parts) == 7
            and parts[2] not in {"W", "V", "w", "v", "u"}
            and parts[3] in {"FUNC", "OBJECT", "TLS", "IFUNC"}
        ):
            symbols.add(parts[0])
    if not symbols:
        raise CodegenError(f"No external strong symbols found in {elf}")
    return symbols


def relocate_project_includes(left: bytes, right: bytes, native: Path, managed: Path):
    """Normalize only equivalent project-local include references, never defines."""
    pattern = rb"(?m)^#define (\w+_PROJECT_CONFIG_INCLUDE) <([^>\n]+)>$"
    left_refs = {match[1]: match[2] for match in re.finditer(pattern, left)}
    right_refs = {match[1]: match[2] for match in re.finditer(pattern, right)}
    normalized = []
    for name in left_refs.keys() & right_refs.keys():
        a, b = Path(os.fsdecode(left_refs[name])), Path(os.fsdecode(right_refs[name]))
        if not a.is_absolute() or not b.is_absolute():
            continue
        a, b = a.resolve(), b.resolve()
        if not a.is_relative_to(native.resolve()) or not b.is_relative_to(
            managed.resolve()
        ):
            continue
        relative = a.relative_to(native.resolve())
        if (
            relative != b.relative_to(managed.resolve())
            or a.read_bytes() != b.read_bytes()
        ):
            continue
        token = os.fsencode(f"@PROJECT@/{relative}")
        left = left.replace(b"<" + left_refs[name] + b">", b"<" + token + b">")
        right = right.replace(b"<" + right_refs[name] + b">", b"<" + token + b">")
        normalized.append(os.fsdecode(name))
    return left, right, sorted(normalized)


def compare_applications(native: Path, managed: Path, headers: list[str], nm: str):
    native_root = generated_headers(native / "build", headers, complete=False)
    managed_root = generated_headers(managed / "build", headers)
    active = {str(path.relative_to(native_root)) for path in native_root.rglob("*.h")}
    unknown = active - set(headers)
    if unknown:
        raise CodegenError(f"Unmodeled native headers: {sorted(unknown)}")
    differences = {}
    relocations = {}
    for header in sorted(active):
        left = (native_root / header).read_bytes()
        right = (managed_root / header).read_bytes()
        if left != right:
            left, right, normalized = relocate_project_includes(
                left, right, native, managed
            )
            if normalized:
                relocations[header] = normalized
        if left != right:
            differences[header] = {
                "native": str(native_root / header),
                "managed": str(managed_root / header),
            }
    elfs = []
    for project in (native, managed):
        candidates = list((project / "build").glob("*.elf"))
        if len(candidates) != 1:
            raise CodegenError(f"Expected one application ELF in {project}")
        elfs.append(candidates[0])
    left, right = [strong_symbols(elf, nm) for elf in elfs]
    return {
        "passed": not differences and left == right,
        "header_count": len(active),
        "managed_extra_headers": sorted(set(headers) - active),
        "verified_project_include_relocations": relocations,
        "header_differences": differences,
        "native_only_symbols": sorted(left - right),
        "managed_only_symbols": sorted(right - left),
        "native_strong_symbol_count": len(left),
        "managed_strong_symbol_count": len(right),
    }


def static_ram_bytes(layout: list[dict]) -> int:
    # DIRAM is shared instruction/data memory. Count it once, excluding RTC and PSRAM.
    used = sum(
        region["used"]
        for region in layout
        if region["name"] in {"DRAM", "IRAM", "DIRAM"}
    )
    if used <= 0:
        raise CodegenError("No internal RAM usage in ESP-IDF size report")
    return used


def application_size(project: Path):
    build = project / "build"
    description = json.loads((build / "project_description.json").read_text())
    image = build / description["app_bin"]
    map_file = (build / description["app_elf"]).with_suffix(".map")
    layout = json.loads(
        run(
            [sys.executable, "-m", "esp_idf_size", "--format", "json2", str(map_file)],
            # ESP-IDF 5.4 ships both frontends; only NG supports memory-region JSON.
            env={**os.environ, "ESP_IDF_SIZE_NG": "1"},
        )
    )["layout"]
    flash = image.stat().st_size
    if not flash:
        raise CodegenError(f"Empty application image: {image}")
    return {"static_ram": static_ram_bytes(layout), "app_flash": flash}


def compare_sizes(native: Path, managed: Path):
    baseline = application_size(native)
    candidate = application_size(managed)
    return {
        "native": baseline,
        "managed": candidate,
        "delta": {key: candidate[key] - value for key, value in baseline.items()},
    }


def compiler_nm(project: Path):
    cache = (project / "build/CMakeCache.txt").read_text()
    match = re.search(r"^CMAKE_NM:[^=]+=([^\n]+)$", cache, re.MULTILINE)
    if not match or not Path(match[1]).is_file():
        raise CodegenError(f"CMake did not identify a usable target nm in {project}")
    return match[1]
