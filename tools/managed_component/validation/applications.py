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

"""Prepare equivalent application inputs and build native SDK/local overrides."""

import json
import os
from pathlib import Path
import re
import shutil
import subprocess

import yaml

from utils.execution import CodegenError
from utils.paths import REPOSITORY


def prepare_application(
    name: str,
    config: dict,
    package: Path,
    work: Path,
    *,
    repository: Path = REPOSITORY,
    native: bool = False,
) -> tuple[Path, Path]:
    example = Path(config.get("example", name))
    if example.is_absolute() or ".." in example.parts:
        raise CodegenError(f"Invalid example path: {example}")
    original = repository / "examples" / example
    cmake = (original / "CMakeLists.txt").read_bytes()
    projects = list(re.finditer(rb"(?im)^[ \t]*project[ \t]*\(", cmake))
    if len(projects) != 1:
        raise CodegenError(f"Expected one project() declaration in {original}")
    if not native and (original / "matter_components.cmake").exists():
        raise CodegenError(f"Validation hook would overwrite a file in {original}")
    workspace = work / ("native-applications" if native else "applications") / name
    destination = workspace / "examples" / example
    shutil.copytree(
        original,
        destination,
        ignore=shutil.ignore_patterns(
            "build",
            "managed_components",
            "sdkconfig",
            "sdkconfig.old",
            "dependencies.lock",
        ),
    )
    shutil.copytree(repository / "device_hal", workspace / "device_hal")
    shutil.copytree(repository / "examples/common", workspace / "examples/common")
    if config.get("external_platform"):
        # Both copies use the same platform so GN's header provenance is identical.
        platform = work / "external-platforms" / name / "platform/ESP32_custom"
        sdk = Path("connectedhomeip/connectedhomeip")
        if native:
            shutil.copytree(repository / sdk / "src/platform/ESP32", platform)
            shutil.copytree(
                repository / "examples/common/external_platform",
                platform,
                dirs_exist_ok=True,
            )
        base = (repository if native else package) / sdk / "config/esp32"
        defaults = destination / config["defaults"][0]
        settings = defaults.read_text()
        for key, path in (("DIR", platform), ("INCLUDE_DIR", platform.parent.parent)):
            settings = re.sub(
                rf"^CONFIG_CHIP_EXTERNAL_PLATFORM_{key}=.*$",
                f'CONFIG_CHIP_EXTERNAL_PLATFORM_{key}="{os.path.relpath(path, base)}"',
                settings,
                flags=re.MULTILINE,
            )
        defaults.write_text(settings)
    # IDF resolves duplicate component names in favor of the last directory.
    hook = (
        b'list(APPEND EXTRA_COMPONENT_DIRS "${MATTER_SDK_PATH}/config/esp32/components/chip")\n'
        if native
        else b'include("${CMAKE_CURRENT_LIST_DIR}/matter_components.cmake")\n'
    )
    position = projects[0].start()
    (destination / "CMakeLists.txt").write_bytes(
        cmake[:position] + hook + cmake[position:]
    )
    if not native:
        shutil.copyfile(
            Path(__file__).with_name("matter_components.cmake"),
            destination / "matter_components.cmake",
        )
        descriptor = destination / "main/idf_component.yml"
        data = yaml.safe_load(descriptor.read_text()) if descriptor.is_file() else {}
        data.setdefault("dependencies", {})["espressif/esp_matter"] = {
            "override_path": str(package)
        }
        descriptor.write_text(yaml.safe_dump(data, sort_keys=False))
    return destination, repository if native else workspace


def check_upstream_arguments(
    native: Path, managed: Path, repository: Path, package: Path
):
    """Compare the bridge against the upstream input before GN adds compiler flags."""
    expected = native / "build/esp-idf/chip/args.gn.in"
    actual = managed / "build/esp-idf/esp_matter/managed_component_args.gn"
    # Only the absolute locations of the copied app and CHIP checkout may differ.
    sdk = Path("connectedhomeip/connectedhomeip")
    arguments = actual.read_text().replace(f"{package / sdk}/", f"{repository / sdk}/")
    # External directories are GN-root-relative in each checkout.
    for key in ("chip_platform_target", "chip_external_platform_include_dir"):
        match = re.search(rf'^{key} = "//(.+)"$', arguments, re.MULTILINE)
        if match:
            path = package / sdk / "config/esp32" / match[1]
            relative = os.path.relpath(path, repository / sdk / "config/esp32")
            arguments = arguments.replace(match[0], f'{key} = "//{relative}"')
    if arguments.replace(f"{managed}/", f"{native}/") != expected.read_text():
        raise CodegenError(
            f"Managed arguments differ from upstream: {actual} vs {expected}"
        )


def build_application(
    name: str,
    config: dict,
    project: Path,
    package: Path,
    jobs: int,
    *,
    esp_matter_path: Path,
    native: bool = False,
    repository: Path = REPOSITORY,
):
    environment = os.environ.copy()
    environment["ESP_MATTER_PATH"] = str(esp_matter_path)
    environment.pop("ESP_MATTER_DEVICE_PATH", None)
    # Remove publisher tools while retaining plain ESP-IDF tools. A component
    # accidentally invoking Matter bootstrap/GN must fail rather than use them.
    gn_command = shutil.which("gn")
    gn_directory = Path(gn_command).parent.resolve() if gn_command else None
    if not native:
        environment["PATH"] = os.pathsep.join(
            entry
            for entry in environment["PATH"].split(os.pathsep)
            if "/.environment/" not in entry and Path(entry).resolve() != gn_directory
        )
    environment["IDF_CCACHE_ENABLE"] = "1"
    defaults = [str(project / filename) for filename in config["defaults"]]
    settings = config.get("sdkconfig", [])
    if settings:
        overlay = project / "sdkconfig.pipeline"
        with overlay.open("x") as output:
            output.write("\n".join(settings) + "\n")
        defaults.append(str(overlay))
    command = [
        shutil.which("idf.py") or "idf.py",
        "-C",
        str(project),
        "-D",
        f"IDF_TARGET={config['target']}",
        "-D",
        f"SDKCONFIG_DEFAULTS={';'.join(defaults)}",
        "reconfigure",
    ]
    log = project / "validation.log"
    with log.open("w") as output:
        result = subprocess.run(
            command,
            env=environment,
            stdout=output,
            stderr=subprocess.STDOUT,
            timeout=300,
        )
        if result.returncode == 0:
            if settings:
                actual = (project / "sdkconfig").read_text().splitlines()
                if missing := set(settings).difference(actual):
                    raise CodegenError(
                        f"{name}: inactive sdkconfig settings: {sorted(missing)}"
                    )
            result = subprocess.run(
                [
                    shutil.which("ninja") or "ninja",
                    "-C",
                    str(project / "build"),
                    f"-j{jobs}",
                ],
                env=environment,
                stdout=output,
                stderr=subprocess.STDOUT,
                timeout=1800,
            )
    description = project / "build/project_description.json"
    resolved = False
    if description.is_file():
        data = json.loads(description.read_text())
        paths = {Path(path).resolve() for path in data["build_component_paths"] if path}
        reference = {
            (repository / "components/esp_matter").resolve(),
            (
                repository
                / "connectedhomeip/connectedhomeip/config/esp32/components/chip"
            ).resolve(),
        }
        candidate = {package.resolve()}
        required, forbidden = (
            (reference, candidate) if native else (candidate, reference)
        )
        forbidden = forbidden | {(repository / "components/chip").resolve()}
        if missing := required - paths:
            raise CodegenError(
                f"{name}: ESP-IDF did not discover components: {missing}"
            )
        if leaked := forbidden & paths:
            raise CodegenError(f"{name}: unexpected components in build: {leaked}")
        resolved = package.resolve() in paths
    elif result.returncode == 0:
        raise CodegenError(f"{name}: missing ESP-IDF component metadata: {description}")
    return {
        "passed": result.returncode == 0,
        "exit_code": result.returncode,
        "candidate_resolved": resolved if not native else None,
        "log": str(log),
        "target": config["target"],
    }
