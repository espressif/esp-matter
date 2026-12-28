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

"""Stage branch-owned packaging declarations and pack a local-only candidate."""

import hashlib
import json
from pathlib import Path
import shutil
import tarfile

from utils.cmake import cmake_statements, cmake_text, parse_cmake, render_template
from code_generation.include_tree import export_include
from code_generation.sdk_bridge import sdk_config_bridge
from utils.execution import CodegenError, run
from utils.paths import (
    ARTIFACTS_RELATIVE_PATH,
    INPUTS_RELATIVE_PATH,
    REPOSITORY,
    TOOL_DIRECTORY,
)
from utils.inputs import (
    checkout_inputs,
    verify_checkout_inputs,
    verify_generated_sources,
)

from .payload import load_payload_policy, publication_payload
from .manifest import generate_manifest, sdk_scopes, tracked_payload

SDK_COMPONENTS = (
    "esp_matter",
    "esp_matter_bridge",
    "esp_matter_console",
    "esp_matter_controller",
)


def sdk_declarations(cmake_file: Path) -> str:
    """Snapshot native source/options logic, replacing only the IDF registration call."""
    tree = parse_cmake(cmake_file.read_text())
    registrations = [
        node
        for node in cmake_statements(tree)
        if node.get_funname() == "idf_component_register"
    ]
    if len(registrations) != 1:
        raise CodegenError(f"Expected one native SDK registration in {cmake_file}")
    registrations[0].funnode.token.spelling = "managed_component_declare_sdk"
    return cmake_text(tree)


def stage_package(
    generated: Path,
    work: Path,
    *,
    repository: Path = REPOSITORY,
):
    inputs = {
        path: checkout_inputs(path, exclude=(work,))
        for path in {repository.resolve(), REPOSITORY}
    }
    manifest = json.loads((generated / "gn/manifest.json").read_text())
    publication = load_payload_policy(repository)
    sdk = repository / "connectedhomeip/connectedhomeip"
    verify_generated_sources(sdk / "config/esp32", manifest)
    if not manifest.get("resolution"):
        raise CodegenError(
            "Application validation requires generated argument resolution"
        )
    source = work / "package-source"
    source.mkdir(parents=True)
    for entry in (
        "Kconfig",
        INPUTS_RELATIVE_PATH / "idf_component_base.yml",
    ):
        if not (repository / entry).is_file():
            raise CodegenError(
                f"Missing checkout packaging input: {repository / entry}"
            )
    selected = [
        name
        for name in (
            "Kconfig",
            "LICENSE",
            "README.md",
            "CHANGELOG.md",
        )
        if (repository / name).is_file()
    ]
    for relative in selected:
        shutil.copyfile(repository / relative, source / relative)
    policy = repository / INPUTS_RELATIVE_PATH / "component_sources.cmake"
    (source / "CMakeLists.txt").write_text(
        render_template(
            "component.cmake.jinja",
            {
                "source_policy": policy.read_text(),
                "requirements": publication["requirements"],
                "property_requirements": publication["property_requirements"],
                "sdk_integration": render_template(
                    "sdk_components.cmake.jinja",
                    {
                        "sdk_components": SDK_COMPONENTS,
                        "artifacts_directory": str(ARTIFACTS_RELATIVE_PATH),
                        "component_root": "${_managed_component_root}",
                    },
                ),
                "artifacts_directory": str(ARTIFACTS_RELATIVE_PATH),
            },
        )
    )
    payload = set(selected) | {"CMakeLists.txt"}
    component_files = run(
        ["git", "ls-files", "-z", "--", "components"], cwd=repository
    ).split("\0")
    for relative in component_files:
        if not relative or not (repository / relative).is_file():
            continue
        destination = source / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(repository / relative, destination)
        payload.add(relative)
    artifacts = source / ARTIFACTS_RELATIVE_PATH
    export_include(generated, artifacts)
    upstream = sdk / "config/esp32/components/chip/CMakeLists.txt"
    (artifacts / "sdkconfig_bridge.cmake").write_text(
        sdk_config_bridge(upstream.read_text())
    )
    shutil.copyfile(
        TOOL_DIRECTORY / "runtime/parse_arguments.py", artifacts / "parse_arguments.py"
    )
    declarations = artifacts / "sdk_declarations.cmake"
    declarations.write_text(
        render_template(
            "sdk_declarations.cmake.jinja",
            {
                "sdk_declarations": {
                    name: sdk_declarations(
                        source / "components" / name / "CMakeLists.txt"
                    )
                    for name in SDK_COMPONENTS
                }
            },
        )
    )
    payload.add(str(declarations.relative_to(source)))
    prefix = sdk.relative_to(repository)
    targets = [
        entry for group in manifest["source_selection"].values() for entry in group
    ]
    coverage = publication_payload(
        sdk,
        prefix,
        publication,
        {path for target in targets for path in target["paths"]},
        {path for target in targets for path in target["include_dirs"]},
    )
    scopes, selected = sdk_scopes(
        sdk,
        prefix,
        coverage["scopes"],
        include_directories=coverage["include_directories"],
        consumers=[source / relative for relative in payload],
    )
    sdk_payload = tracked_payload(sdk, selected)
    missing = set(coverage["required_files"]) - set(sdk_payload)
    if missing:
        raise CodegenError(
            f"Publication dependencies are not tracked/selected: {sorted(missing)}"
        )
    for relative in sdk_payload:
        destination = source / "connectedhomeip/connectedhomeip" / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(sdk / relative, destination)
        payload.add(str(destination.relative_to(source)))
    payload.update(
        str(path.relative_to(source)) for path in artifacts.rglob("*") if path.is_file()
    )
    includes = generate_manifest(source, payload, repository, scopes=scopes)
    dist = work / "dist"
    run(
        [
            shutil.which("compote") or "compote",
            "component",
            "pack",
            "--name",
            "esp_matter",
            "--project-dir",
            str(source),
            "--dest-dir",
            str(dist),
        ]
    )
    archives = list(dist.glob("*.tgz")) + list(dist.glob("*.tar.gz"))
    if len(archives) != 1:
        raise CodegenError(f"Expected one component archive, found {archives}")
    extracted = work / "extracted" / "esp_matter"
    extracted.mkdir(parents=True)
    with tarfile.open(archives[0]) as archive:
        archive.extractall(extracted, filter="data")
    if not (extracted / "idf_component.yml").is_file():
        raise CodegenError("Component archive did not extract as a component root")
    # The test must not inherit source-tree links or accidentally read excluded
    # files from the SDK. Matter components are discovered only in this root.
    if any(path.is_symlink() for path in extracted.rglob("*")):
        raise CodegenError("Extracted candidate contains source-tree symlinks")
    archived = {
        str(path.relative_to(extracted))
        for path in extracted.rglob("*")
        if path.is_file()
    }
    expected = set(includes)
    if archived != expected:
        raise CodegenError(
            f"Archive payload differs: missing={sorted(expected - archived)}, extra={sorted(archived - expected)}"
        )
    for path, fingerprint in inputs.items():
        verify_checkout_inputs(path, fingerprint, exclude=(work,))
    return extracted, {
        "publication_files": len(includes),
        "archive": str(archives[0]),
        "sha256": hashlib.sha256(archives[0].read_bytes()).hexdigest(),
        "generated_headers": [entry["label"] for entry in manifest["targets"]],
        "publication": coverage,
    }
