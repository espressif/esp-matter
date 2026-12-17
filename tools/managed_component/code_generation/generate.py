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

"""Generate CMake from selected upstream GN declarations."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path
import re
import shutil

from utils.cmake import render_template
from utils.execution import CodegenError, run

from .action_inputs import action_inputs
from .gn_profile import (
    Variants,
    bridge_argument_writes,
    profile_constants,
    profile_domains,
    specialize,
)
from .gn_compiler import (
    Compiler,
    assigned_names,
    find_target,
    gn_json,
)
from .resolve_args import ArgumentResolver, references, target_body


def generate(
    root: Path,
    build: Path,
    labels: list[str],
    output: Path,
    gn: str = "gn",
    *,
    source_policy: Path | None = None,
    profile_build: Path | None = None,
    graph: dict | None = None,
):
    if output.exists() and (not output.is_dir() or any(output.iterdir())):
        raise CodegenError(f"Use an empty output directory: {output}")
    if graph is None:
        graph = gn_json(
            gn, root, "desc", str(build), "*", "--default-toolchain", "--format=json"
        )
    arguments = {
        item["name"]: item
        for item in gn_json(gn, root, "args", str(build), "--list", "--json")
    }
    manifest = {
        "format": 1,
        "gn_version": run([gn, "--version"]).strip(),
        "targets": [],
        "sources": {},
    }
    builtin_types = {"root_gen_dir": "string", "root_build_dir": "string"}
    native_arguments = arguments.copy()
    arguments.update({name: {"type": kind} for name, kind in builtin_types.items()})
    bridge_path = root / "components/chip/CMakeLists.txt"
    bridge = bridge_path.read_text() if bridge_path.is_file() else ""
    if bridge_path.is_file():
        manifest["sources"]["components/chip/CMakeLists.txt"] = hashlib.sha256(
            bridge_path.read_bytes()
        ).hexdigest()
    # Publishing profile and oracle/customer overrides are distinct inputs.
    # An args.gn override must not redefine the immutable SDK profile or its domains.
    profile_arguments = arguments
    if profile_build is not None and profile_build != build:
        profile_arguments = {
            item["name"]: item
            for item in gn_json(
                gn, root, "args", str(profile_build), "--list", "--json"
            )
        }
    writes = bridge_argument_writes(bridge)
    constants = profile_constants(profile_arguments, writes)
    manifest["profile"] = constants.copy()
    domains = profile_domains(profile_arguments, writes)
    manifest["profile_domains"] = domains
    constants.update(
        {name: Variants(tuple(values)) for name, values in domains.items()}
    )
    functions = []
    trees = {}
    writer = None
    resolver = ArgumentResolver(root, build, gn, native_arguments, constants)
    constants = resolver.proven_constants()
    manifest["sources"].update(
        {
            path: hashlib.sha256(
                (root / path[2:] if path.startswith("//") else Path(path)).read_bytes()
            ).hexdigest()
            for path in resolver.trees
        }
    )
    source_selections = {}
    needed = set()
    if source_policy is not None:
        from .sources import source_jobs

        source_root = json.loads(
            arguments["chip_root"].get("current", arguments["chip_root"]["default"])[
                "value"
            ]
        )
        if (
            not source_root.startswith("//")
            or (root / source_root[2:]).resolve() != root.parent.parent.resolve()
        ):
            raise CodegenError("Source generation requires the native ESP32 SDK root")
        source_arguments = {
            **arguments,
            **{name: {"type": kind} for name, kind in resolver.types.items()},
        }
        jobs, source_selections, hashes, inputs = source_jobs(
            root,
            gn,
            source_arguments,
            {**constants, "chip_root": source_root},
            source_policy,
            graph,
        )
        functions.extend(jobs)
        manifest["sources"].update(hashes)
        needed.update(inputs)
    targets = {}
    for label in sorted(set(labels)):
        match = re.fullmatch(r"//([^:]*):([A-Za-z0-9_.-]+)", label)
        if (
            not match
            or match.group(1).startswith("/")
            or ".." in Path(match.group(1)).parts
        ):
            raise CodegenError(
                f"Expected an explicit GN label without a toolchain: {label}"
            )
        directory, name = match.groups()
        relative = (directory + "/" if directory else "") + "BUILD.gn"
        source = (root / relative).resolve()
        if relative not in trees:
            trees[relative] = specialize(
                json.loads(run([gn, "format", "--dump-tree=json", str(source)])),
                constants,
            )
            manifest["sources"][relative] = hashlib.sha256(
                source.read_bytes()
            ).hexdigest()
        tree = trees[relative]
        matches = find_target(tree, name)
        if not matches:
            raise CodegenError(f"{relative}: no definition of {name}")
        targets[label] = (directory, relative, matches)
        for node, guards in matches:
            body = target_body(tree, node)
            reads = references(body)
            needed |= (reads - assigned_names(body)) | (reads & set(arguments))
            for guard, _ in guards:
                needed |= references(guard)
    descriptions = [graph[label] for label in labels]
    toolchains = {entry["toolchain"] for entry in descriptions if "toolchain" in entry}
    if len(toolchains) != 1:
        raise CodegenError("The ESP32 resolver requires one GN toolchain context")
    toolchain = next(iter(toolchains))
    resolver_lines, types, sources = resolver.compile(
        needed - set(builtin_types),
        {"current_toolchain": toolchain, "default_toolchain": toolchain},
        # The platform source group owns its GN declarations as well as its sources.
        platform_modules={
            entry["label"].split(":")[0] + "/BUILD.gn": platform
            for platform in domains.get("chip_device_platform", [])
            for entry in source_selections.get(platform, [])
        },
    )
    arguments.update(
        {name: {"type": kind} for name, kind in types.items() if name not in arguments}
    )
    manifest["resolution"] = {"bindings": types}
    manifest["sources"].update(sources)
    for label, (directory, relative, matches) in targets.items():
        function = (
            "managed_component_" + hashlib.sha256(label.encode()).hexdigest()[:12]
        )
        variants, inputs, outputs = [], {}, set()
        for index, (node, guards) in enumerate(matches):
            compiler = Compiler(
                label, relative, target_body(trees[relative], node), guards, arguments
            )
            variant_name = (
                function if len(matches) == 1 else f"{function}_variant_{index}"
            )
            functions.append(
                {
                    "label": label,
                    "name": variant_name,
                    "lines": compiler.compile(),
                }
            )
            variants.append({"name": variant_name, "kind": node["value"]})
            inputs.update(compiler.inputs)
            outputs.update(compiler.exports)
        if len(matches) > 1:
            wrapper = render_template(
                "variants.cmake.jinja",
                {
                    "name": function,
                    "label": label,
                    "variants": variants,
                    "outputs": sorted(outputs),
                },
            )
            functions.append(
                {
                    "label": label,
                    "name": function,
                    "wrapper": wrapper,
                }
            )
        kind = (
            "buildconfig_header"
            if any(variant["kind"] == "buildconfig_header" for variant in variants)
            else matches[0][0]["value"]
        )
        item = {
            "label": label,
            "kind": kind,
            "function": function,
            "inputs": dict(sorted(inputs.items())),
            "outputs": sorted(outputs),
        }
        manifest["targets"].append(item)
        if kind == "buildconfig_header":
            # Resolve the existing generator through GN, not a guessed repository layout.
            dependencies = graph[label]["deps"]
            actions = [
                graph[dependency]
                for dependency in dependencies
                if graph[dependency].get("type") == "action"
            ]
            if len(actions) != 1 or not actions[0].get("script", "").endswith(
                "/write_buildconfig_header.py"
            ):
                raise CodegenError(
                    f"{label}: unsupported buildconfig_header implementation"
                )
            action_arguments = actions[0].get("args", [])
            if (
                len(action_arguments) != 8
                or set(action_arguments[::2])
                != {"--output", "--rulename", "--gen-dir", "--definitions"}
                or actions[0].get("response_file_contents", [])[:1] != ["--defines"]
            ):
                raise CodegenError(f"{label}: unsupported header writer invocation")
            candidate = (root / actions[0]["script"][2:]).resolve()
            if writer is not None and candidate != writer:
                raise CodegenError("Multiple header writers are unsupported")
            writer = candidate
            item["rulename"] = actions[0]["args"][
                actions[0]["args"].index("--rulename") + 1
            ]
            item["header_file"] = actions[0]["args"][
                actions[0]["args"].index("--output") + 1
            ]
        elif kind == "action":
            action = graph[label]
            if (
                action.get("response_file_contents")
                or action.get("depfile")
                or len(action.get("outputs", [])) != 1
            ):
                raise CodegenError(
                    f"{label}: only single-header actions without response files or depfiles are supported"
                )
            script = (root / action["script"][2:]).resolve()
            if script.suffix != ".py" or not script.is_file():
                raise CodegenError(
                    f"{label}: expected an upstream Python header generator"
                )
            generated_root = build / "gen/include"
            header = Path(action["outputs"][0]).relative_to(generated_root)
            if ".." in header.parts:
                raise CodegenError(f"Unsafe header action output: {header}")
            item.update(
                {
                    "header_file": str(header),
                    "script": action["script"],
                    "resource_file": f"actions/{header.with_suffix('')}/{script.name}",
                    "directory": directory,
                    "script_sha256": hashlib.sha256(script.read_bytes()).hexdigest(),
                    "publisher_script": str(script),
                    "publisher_inputs": [
                        str(path) for path in action_inputs(root, script, action, build)
                    ],
                }
            )
    if writer is not None:
        manifest["writer_sha256"] = hashlib.sha256(writer.read_bytes()).hexdigest()
    cmake = render_template(
        "chip_config.cmake.jinja",
        {
            "functions": functions,
            "writer": writer,
            "resolver_lines": resolver_lines,
            "targets": manifest["targets"],
            "profile": {
                name: (
                    ("true" if value else "false")
                    if isinstance(value, bool)
                    else str(value)
                )
                for name, value in sorted(manifest["profile"].items())
            },
            "domains": domains,
        },
    )
    # Compile all targets before touching the destination: unsupported constructs
    # must not leave a partially generated package behind.
    output.mkdir(parents=True, exist_ok=True)
    if source_policy is not None:
        manifest["source_selection"] = source_selections
        (output / "sources.cmake").write_text(
            render_template(
                "sources.cmake.jinja",
                {
                    "groups": source_selections,
                    "sdk_prefix": source_root + "/",
                },
            )
        )
    (output / "chip_config.cmake").write_text(cmake)
    if writer is not None:
        shutil.copyfile(writer, output / "write_buildconfig_header.py")
    for item in manifest["targets"]:
        if item["kind"] != "action":
            continue
        # Each header owns its generator and sibling inputs, even when two
        # upstream directories use the same script name.
        script = Path(item.pop("publisher_script"))
        directory = Path(item["resource_file"]).parent
        item["resources"] = {}
        for source in item.pop("publisher_inputs"):
            resource = Path(source)
            relative = directory / resource.relative_to(script.parent)
            destination = output / relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            if (
                destination.exists()
                and destination.read_bytes() != resource.read_bytes()
            ):
                raise CodegenError(f"Conflicting header resources: {destination}")
            shutil.copyfile(resource, destination)
            item["resources"][str(relative)] = hashlib.sha256(
                resource.read_bytes()
            ).hexdigest()
    (output / "manifest.json").write_text(
        json.dumps(manifest, indent=2, sort_keys=True) + "\n"
    )
    return manifest
