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

"""Discover and generate the ESP32 library's complete generated include tree."""

import json
from pathlib import Path
import shutil

from utils.cmake import render_template
from utils.execution import CodegenError


def discover(graph: dict, build: Path):
    pending, closure = ["//:esp32"], set()
    while pending:
        label = pending.pop()
        if label in closure:
            continue
        if label not in graph:
            raise CodegenError(f"Missing native dependency: {label}")
        closure.add(label)
        for field in ("deps", "public_deps", "data_deps"):
            pending.extend(graph[label].get(field, []))
    actions = {
        label
        for label in closure
        if graph[label].get("type") == "action"
        and any(
            Path(output).is_relative_to(build / "gen/include")
            for output in graph[label].get("outputs", [])
        )
    }
    writers = {
        label
        for label in actions
        if graph[label].get("script", "").endswith("/write_buildconfig_header.py")
    }
    targets = {
        label
        for label in closure
        if graph[label].get("type") == "source_set"
        and set(graph[label].get("deps", [])) & writers
    }
    owned = set().union(
        *(set(graph[label].get("deps", [])) & writers for label in targets)
    )
    if owned != writers:
        raise CodegenError(
            f"Generated configuration actions have no source-set owner: {writers - owned}"
        )
    return sorted(targets | (actions - writers))


def export_include(generated: Path, output: Path):
    """Export only consumer dependencies; retain the manifest with the publisher."""
    if output.exists() and (not output.is_dir() or any(output.iterdir())):
        raise CodegenError(f"Use an empty publish directory: {output}")
    manifest = json.loads((generated / "gn/manifest.json").read_text())
    files = {"chip_config.cmake"}
    if "source_selection" in manifest:
        files.add("sources.cmake")
    for target in manifest["targets"]:
        if target["kind"] == "buildconfig_header":
            files.add("write_buildconfig_header.py")
        elif target["kind"] == "action":
            files.update(target["resources"])
    for relative in sorted(files):
        path = Path(relative)
        if path.is_absolute() or ".." in path.parts:
            raise CodegenError(f"Unsafe header resource path: {relative}")
        destination = output / path
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(generated / "gn" / path, destination)
    (output / "headers.cmake").write_text(
        render_template(
            "generated_headers.cmake.jinja",
            {"targets": manifest["targets"]},
        )
    )
    return manifest
