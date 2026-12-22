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

"""Native GN/Ninja oracle for configuration-sensitive, incremental header generation."""

from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys

from utils.cmake import quote
from code_generation.gn_compiler import gn_json, string_parts
from code_generation.generate import generate
from code_generation.include_tree import discover, export_include
from utils.inputs import checkout_inputs, input_digest, verify_checkout_inputs
from utils.execution import CodegenError, run
from code_generation.sources import SOURCE_SUFFIXES
from utils.paths import ARTIFACTS_RELATIVE_PATH


def native_profiles(root, work, matrix, gn):
    builds = {}
    for name, overrides in [("defaults", ""), *matrix["cases"].items()]:
        build = work / "native-headers" / name
        try:
            run(
                [
                    gn,
                    "gen",
                    str(build),
                    f"--root={root}",
                    "--fail-on-unused-args",
                    f"--args={matrix['native_arguments']} {overrides}".rstrip(),
                ]
            )
        except CodegenError as error:
            if "_PW_ACTUAL_ENVIRONMENT_ROOT" not in str(error):
                raise
            raise CodegenError(
                f"{error}\nActivate this checkout's bootstrapped CHIP publisher environment; "
                "_PW_ACTUAL_ENVIRONMENT_ROOT must point to its generated environment directory. "
                "Having GN on PATH alone is insufficient."
            ) from error
        builds[name] = build
    return builds


def native_inputs(gn: str, build: Path):
    tree = json.loads(run([gn, "format", "--dump-tree=json", str(build / "args.gn")]))
    values = {}
    for node in tree["child"]:
        if node["type"] != "BINARY" or node["value"] != "=":
            raise CodegenError(
                "The validation oracle requires literal native arguments"
            )
        name, value = node["child"]
        if value["type"] == "UNARY" and value["value"] == "-":
            values[name["value"]] = "-" + value["child"][0]["value"]
        elif value["type"] == "LITERAL":
            literal = value["value"]
            if literal.startswith('"'):
                parts = string_parts(literal)
                if any(kind != "text" for kind, _ in parts):
                    raise CodegenError("Nonliteral native argument")
                literal = "".join(text for _, text in parts)
            values[name["value"]] = literal
        else:
            raise CodegenError(f"Unsupported native validation input: {value['type']}")
    return values


def consume_script(
    cmake: str, script: Path, destination: Path, *, expect_failure: str | None = None
):
    environment = os.environ.copy()
    # CMake and Python are invoked by absolute path. No GN, Ninja, activation,
    # Pigweed, SDK checkout, or executable from the publisher PATH is available.
    environment["PATH"] = str(destination / "empty-path")
    environment.pop("ESP_MATTER_PATH", None)
    environment.pop("PYTHONPATH", None)
    result = subprocess.run(
        [cmake, "-P", str(script)],
        env=environment,
        cwd=destination,
        text=True,
        capture_output=True,
        timeout=60,
    )
    detail = result.stdout + result.stderr
    if expect_failure is not None:
        if result.returncode == 0 or expect_failure not in " ".join(detail.split()):
            raise CodegenError(
                f"Expected {expect_failure!r}, got exit {result.returncode}: {detail}"
            )
    elif result.returncode:
        raise CodegenError(f"Isolated CMake consumer failed: {detail}")


def snapshot(directory):
    return {
        str(path.relative_to(directory)): hashlib.sha256(path.read_bytes()).hexdigest()
        for path in sorted(directory.rglob("*"))
        if path.is_file()
    }


def source_checks(manifest, destination):
    commands = [f'file(WRITE {quote(str(destination / "sources.txt"))} "")']
    for entries in manifest.get("source_selection", {}).values():
        for entry in entries:
            commands += [
                'set(_mc_source_include_dirs "")',
                f"{entry['function']}(_mc_source)",
                f'file(APPEND {quote(str(destination / "sources.txt"))} "{entry["label"]}\\t${{_mc_source_enabled}}\\t${{_mc_source_sources}}\\t${{_mc_source_include_dirs}}\\n")',
            ]
    return commands


def compare_sources(root, destination, manifest, graph, sdk_includes):
    entries = {
        entry["label"]: entry
        for group in manifest["source_selection"].values()
        for entry in group
    }
    roots = {path for entry in entries.values() for path in entry["include_dirs"]}
    count = 0
    for line in (destination / "sources.txt").read_text().splitlines():
        label, enabled, sources, includes = line.split("\t")
        native = graph.get(label)
        if enabled != "true":
            if native and any(
                Path(path).suffix in SOURCE_SUFFIXES
                for path in native.get("sources", [])
            ):
                raise CodegenError(
                    f"Native GN source target was disabled by CMake: {label}"
                )
            continue
        if native is None:
            # GN loads only modules reachable from the profile's roots. Optional
            # SDK groups (e.g. shell) are checked when a profile enables them.
            continue
        expected = {
            (root / path[2:]).resolve()
            for path in native.get("sources", [])
            if Path(path).suffix in SOURCE_SUFFIXES
        }
        actual = {
            (
                root / path[2:]
                if path.startswith("//")
                else root.parent.parent / entries[label]["module"] / path
            ).resolve()
            for path in sources.split(";")
            if Path(path).suffix in SOURCE_SUFFIXES
        }
        if actual != expected:
            raise CodegenError(
                f"Native GN sources differ: {label}: missing={sorted(map(str, expected - actual))}, extra={sorted(map(str, actual - expected))}"
            )
        # GN resolves public configs transitively. SDK-wide search paths are
        # supplied by the component, not by individual source selectors.
        expected_dirs = []
        for path in native.get("include_dirs", []):
            if not path.startswith("//third_party/connectedhomeip/"):
                continue
            relative = path.removeprefix("//third_party/connectedhomeip/").rstrip("/")
            if relative in roots or (
                sdk_includes is not None and relative not in sdk_includes
            ):
                expected_dirs.append(relative)
        actual_dirs = includes.split(";") if includes else []
        if expected_dirs != actual_dirs:
            raise CodegenError(
                f"Native GN include paths differ: {label}: expected={expected_dirs}, actual={actual_dirs}"
            )
        count += 1
    return count


def validate(
    root: Path,
    work: Path,
    native: dict[str, Path],
    gn: str,
    ninja: str,
    cmake: str,
    *,
    source_policy: Path,
    sdk_includes: set[str] | None = None,
):
    artifact = work / "generated"
    baseline_build = next(iter(native.values()))
    published = work / "publish" / ARTIFACTS_RELATIVE_PATH
    sdk_inputs = checkout_inputs(root.parents[1])
    sdk_digest = input_digest(sdk_inputs)
    results = {}
    source_results = {}
    for index, (name, build) in enumerate(native.items()):
        is_baseline = index == 0
        candidate = artifact if is_baseline else work / "regenerated" / name
        graph = gn_json(
            gn, root, "desc", str(build), "*", "--default-toolchain", "--format=json"
        )
        candidate_manifest = generate(
            root,
            build,
            discover(graph, build),
            candidate / "gn",
            gn,
            profile_build=baseline_build,
            source_policy=source_policy,
            graph=graph,
        )
        verify_checkout_inputs(root.parents[1], sdk_inputs)
        candidate_manifest["sdk_input_digest"] = sdk_digest
        (candidate / "gn/manifest.json").write_text(
            json.dumps(candidate_manifest, indent=2, sort_keys=True) + "\n"
        )
        candidate_export = (
            published if is_baseline else work / "regenerated-publish" / name
        )
        export_include(candidate, candidate_export)
        if is_baseline:
            manifest = candidate_manifest
            headers = sorted(target["header_file"] for target in manifest["targets"])
            expected_artifact = snapshot(published)
        # Native source graphs legitimately differ by configuration; only the
        # exported consumer program must be configuration-independent.
        elif snapshot(candidate_export) != expected_artifact:
            raise CodegenError(
                f"Include artifact depends on validation configuration: {name}"
            )
        values = native_inputs(gn, build)
        destination = work / "consumed" / name
        destination.mkdir(parents=True)
        script = destination / "consume.cmake"
        script.write_text(
            "\n".join(
                [
                    "cmake_minimum_required(VERSION 3.20)",
                    f"set(PYTHON {quote(sys.executable)})",
                ]
                + [
                    f"set(MC_GN_{key} {quote(value)})"
                    for key, value in sorted(values.items())
                ]
                + [
                    f"include({quote(str(published / 'chip_config.cmake'))})",
                    "managed_component_assert_profile()",
                    "managed_component_resolve_args()",
                    f"include({quote(str(published / 'headers.cmake'))})",
                ]
                + source_checks(manifest, destination)
            )
            + "\n"
        )
        consume_script(cmake, script, destination)
        source_results[name] = compare_sources(
            root, destination, manifest, graph, sdk_includes
        )
        run([ninja, "-C", str(build)] + ["gen/include/" + header for header in headers])
        generated = destination / "gen/include"
        actual_headers = sorted(
            str(path.relative_to(generated)) for path in generated.rglob("*.h")
        )
        if actual_headers != headers:
            raise CodegenError(f"Generated include tree is incomplete: {name}")
        for header in headers:
            if (generated / header).read_bytes() != (
                build / "gen/include" / header
            ).read_bytes():
                raise CodegenError(f"Native GN header differs: {name}: {header}")
        mtimes = {header: (generated / header).stat().st_mtime_ns for header in headers}
        consume_script(cmake, script, destination)
        if any(
            (generated / header).stat().st_mtime_ns != mtimes[header]
            for header in headers
        ):
            raise CodegenError(
                f"Unchanged headers were rewritten during reconfigure: {name}"
            )
        results[name] = headers
    project = work / "component-integration"
    project.mkdir()
    (project / "component.cpp").write_text("int component_value() { return 0; }\n")
    (project / "consumer.cpp").write_text(
        "\n".join(f"#include <{header}>" for header in headers)
        + "\nint main() { return 0; }\n"
    )
    (project / "CMakeLists.txt").write_text(
        "\n".join(
            [
                "cmake_minimum_required(VERSION 3.20)",
                "project(include_integration LANGUAGES CXX)",
                "add_library(component STATIC component.cpp)",
                "set(COMPONENT_LIB component)",
                f"include({quote(str(work / 'consumed' / next(iter(native)) / 'consume.cmake'))})",
                "add_executable(consumer consumer.cpp)",
                "target_link_libraries(consumer PRIVATE component)",
            ]
        )
        + "\n"
    )
    run([cmake, "-S", str(project), "-B", str(project / "build"), "-G", "Ninja"])
    run([cmake, "--build", str(project / "build")])
    return {
        "headers": headers,
        "component_public_include_integration": True,
        "artifact_identical_across_configurations": True,
        "unchanged_header_mtimes_preserved": True,
        "cases": results,
        "native_source_targets": source_results,
        "artifact": str(published),
        "publisher_manifest": str(artifact / "gn/manifest.json"),
    }
