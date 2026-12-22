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

"""Translate branch-owned CHIP module scope; GN owns each module's source choices."""

import hashlib
import json
from pathlib import Path
import re

import yaml

from utils.cmake import quote, render_template
from utils.execution import CodegenError, run
from .gn_compiler import Compiler, Value, assigned_names, find_target, references
from .gn_includes import include_resolver
from .gn_profile import specialize
from .resolve_args import live_slice, target_scope, walk

SOURCE_SUFFIXES = {".c", ".cc", ".cpp", ".cxx", ".S"}
# This package integrates the ESP32 SDK, not host Java/JNI or CHIP's test runner.
SOURCE_PROFILE = {
    "matter_enable_java_compilation": False,
    "chip_build_tests": False,
    "current_os": "freertos",
}


class SourceCompiler(Compiler):
    """GN file normalization precedes guards; targets have a child scope."""

    def identifier(self, node):
        if node["value"] not in self.values and node["value"] in self.inherited:
            return self.inherited[node["value"]]
        return super().identifier(node)

    def compile(self, includes=()):
        self.inherited = {"sources": Value("", "list", '""')}
        self.locals = assigned_names(self.prelude)
        self.statements(self.prelude)
        self.inherited.update(self.values)
        self.values = {}
        self.locals = assigned_names(self.body)
        if includes:
            self.emit('set(_mc_includes "")')
            emitted = set()
            for path, guards in includes:
                tests = []
                for condition, expected in guards:
                    test = self.condition(condition)
                    tests.append(f"({test})" if expected else f"NOT ({test})")
                guard = " AND ".join(dict.fromkeys(tests))
                if (path, guard) in emitted:
                    continue
                emitted.add((path, guard))
                if guard:
                    self.emit(f"if({guard})")
                self.emit(f"list(APPEND _mc_includes {quote(path)})")
                if guard:
                    self.emit("endif()")
            self.emit("list(REMOVE_DUPLICATES _mc_includes)")
            self.emit(
                'set(${output_prefix}_include_dirs "${_mc_includes}" PARENT_SCOPE)'
            )
        lines = super().compile()
        value = self.values.get("sources", self.inherited["sources"])
        lines.append(
            f"  set(${{output_prefix}}_sources {value.reference} PARENT_SCOPE)"
        )
        return lines


def source_body(tree, target, guards):
    body = target["child"][1]
    guard_reads = set().union(*(references(guard) for guard, _ in guards))
    prelude = target_scope(tree, target, references(body) | guard_reads | {"sources"})
    body = live_slice(body, {"sources"})
    return live_slice(prelude, references(body) | guard_reads), body


def source_jobs(root, gn, arguments, constants, policy, graph):
    """Return conditional functions and an exhaustive literal-source publish union.

    The module scope is explicit, not sampled from a native configuration's graph.
    Unsupported source expressions fail publication instead of freezing a snapshot.
    """
    groups = yaml.safe_load(policy.read_text())
    sdk = root.parent.parent
    constants = {**constants, **SOURCE_PROFILE}
    prefix = constants["chip_root"] + "/"
    functions, selections, hashes, needed = [], {}, {}, set()
    hashes[str(policy)] = hashlib.sha256(policy.read_bytes()).hexdigest()
    trees = {}
    for entries in groups.values():
        for entry in entries:
            module = entry if isinstance(entry, str) else entry["module"]
            if not re.fullmatch(r"src/[A-Za-z0-9_/-]+", module) or module in trees:
                raise CodegenError(f"Invalid or duplicate source module: {module}")
            filename = sdk / module / "BUILD.gn"
            trees[module] = specialize(
                json.loads(run([gn, "format", "--dump-tree=json", str(filename)])),
                constants,
            )
            hashes[str(filename)] = hashlib.sha256(filename.read_bytes()).hexdigest()

    resolve_includes = include_resolver(trees, prefix)
    for group, entries in groups.items():
        selections[group] = []
        for entry in entries:
            module = entry if isinstance(entry, str) else entry["module"]
            excluded = (
                set() if isinstance(entry, str) else set(entry["exclude_targets"])
            )
            tree = trees[module]
            filename = sdk / module / "BUILD.gn"
            names = set()
            for node in walk(tree):
                if node["type"] != "FUNCTION" or node.get("value") not in {
                    "source_set",
                    "static_library",
                }:
                    continue
                argument = node["child"][0]["child"][0]
                if argument["type"] != "LITERAL":
                    raise CodegenError(
                        f"{filename}: dynamic source target requires integration review"
                    )
                names.add(json.loads(argument["value"]))
            if not excluded <= names:
                raise CodegenError(
                    f"{filename}: unknown excluded source targets: {excluded - names}"
                )
            for name in sorted(names - excluded):
                label = f"{constants['chip_root']}/{module}:{name}"
                variants, jobs, possible = [], [], set()
                roots = set()
                function = (
                    "managed_component_sources_"
                    + hashlib.sha256(label.encode()).hexdigest()[:12]
                )
                for index, (target, guards) in enumerate(find_target(tree, name)):
                    if any(
                        node["type"] == "BINARY"
                        and node["value"] == "="
                        and node["child"][0].get("value") == "testonly"
                        and node["child"][1].get("value") == "true"
                        for node in walk(target["child"][1])
                    ):
                        continue
                    prelude, body = source_body(tree, target, guards)
                    paths = set()
                    for node in walk({"type": "BLOCK", "child": [prelude, body]}):
                        if node["type"] != "LITERAL" or not node["value"].startswith(
                            '"'
                        ):
                            continue
                        value = json.loads(node["value"])
                        if Path(value).suffix not in SOURCE_SUFFIXES:
                            continue
                        for key, replacement in constants.items():
                            if isinstance(replacement, str):
                                value = value.replace("${" + key + "}", replacement)
                        path = (
                            sdk / value[len(prefix) :]
                            if value.startswith(prefix)
                            else sdk / module / value
                        )
                        path = path.resolve()
                        if "$" in value:
                            parent, pattern = (
                                value.rsplit("/", 1) if "/" in value else ("", value)
                            )
                            if "$" in parent:
                                raise CodegenError(
                                    f"{label}: dynamic source directory requires integration review: {value}"
                                )
                            pattern = re.sub(
                                r"\$\{[A-Za-z_][A-Za-z0-9_]*\}", "*", pattern
                            )
                            candidates = sorted((sdk / module / parent).glob(pattern))
                        else:
                            candidates = [path]
                        if not candidates:
                            raise CodegenError(f"{label}: no source matches {value}")
                        for path in candidates:
                            path = path.resolve()
                            if (
                                not path.is_relative_to(sdk.resolve())
                                or not path.is_file()
                            ):
                                raise CodegenError(
                                    f"{label}: unsupported or missing source path: {value}"
                                )
                            paths.add(str(path.relative_to(sdk.resolve())))
                    if not paths:
                        opaque = any(
                            node["type"] == "BINARY"
                            and node["value"] in {"=", "+="}
                            and node["child"][0].get("value") == "sources"
                            and node["child"][1]["type"] != "LIST"
                            for node in walk(body)
                        )
                        if opaque:
                            if label not in graph:
                                raise CodegenError(
                                    f"Missing native target for opaque sources: {label}"
                                )
                            description = graph[label]
                            if any(
                                Path(path).suffix in SOURCE_SUFFIXES
                                for path in description.get("sources", [])
                            ):
                                raise CodegenError(
                                    f"{label}: opaque generated sources require explicit SDK integration"
                                )
                        continue  # Header-only targets remain owned by header generation.
                    compiler = SourceCompiler(
                        label, f"{prefix}{module}/BUILD.gn", body, guards, arguments
                    )
                    compiler.prelude = prelude
                    includes = list(resolve_includes(module, target))
                    roots.update(path for path, _ in includes)
                    lines = compiler.compile(includes)
                    variant = f"{function}_{index}"
                    jobs.append(
                        {
                            "label": label,
                            "name": variant,
                            "lines": lines,
                        }
                    )
                    variants.append({"name": variant, "kind": target["value"]})
                    needed.update(compiler.inputs)
                    possible |= paths
                if not variants:
                    continue
                if len(variants) == 1:
                    jobs[0]["name"] = function
                else:
                    jobs.append(
                        {
                            "label": label,
                            "name": function,
                            "wrapper": render_template(
                                "variants.cmake.jinja",
                                {
                                    "name": function,
                                    "label": label,
                                    "variants": variants,
                                    "outputs": ["sources", "include_dirs"],
                                },
                            ),
                        }
                    )
                functions.extend(jobs)
                selections[group].append(
                    {
                        "label": label,
                        "function": function,
                        "module": module,
                        "paths": sorted(possible),
                        "include_dirs": sorted(roots),
                    }
                )
    return functions, selections, hashes, needed
