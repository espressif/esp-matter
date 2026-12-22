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

"""Resolve SDK-local GN include paths without sampling a build configuration."""

from functools import cache
import json
from pathlib import Path

from utils.execution import CodegenError

from .gn_compiler import find_target, literal_list


def _assignments(block, guards=()):
    for node in block.get("child", []):
        if node["type"] == "CONDITION":
            condition, yes, *otherwise = node["child"]
            yield from _assignments(yes, (*guards, (condition, True)))
            if otherwise:
                branch = otherwise[0]
                if branch["type"] == "CONDITION":
                    branch = {"child": [branch]}
                yield from _assignments(branch, (*guards, (condition, False)))
        elif node["type"] == "BINARY":
            yield node, guards


def include_resolver(trees, prefix):
    """Follow public edges within the branch's module scope, including header-only targets.

    The ESP-IDF bridge owns project-supplied paths and external dependencies.
    Only GN configs and public dependencies propagate to another source target.
    """

    visiting = set()

    @cache
    def exported(module, name):
        if (module, name) in visiting:
            raise CodegenError(f"{module}:{name}: cyclic GN include dependency")
        visiting.add((module, name))
        roots = [
            (path, guards + conditions)
            for target, guards in find_target(trees[module], name)
            for path, conditions in collect(module, target, public=True)
        ]
        visiting.remove((module, name))
        return roots

    def collect(module, target, public=False):
        fields = {"public_configs", "public_deps"}
        if not public or target["value"] == "config":
            fields.update(("include_dirs", "configs", "deps"))
        for node, guards in _assignments(target["child"][1]):
            field, value = node["child"]
            key = field.get("value")
            if key not in fields:
                continue
            items = literal_list(value)
            if items is None:
                if (
                    key == "include_dirs"
                    and value.get("value") != "chip_project_config_include_dirs"
                ):
                    raise CodegenError(
                        f"{module}: unsupported GN include_dirs expression"
                    )
                continue
            for item in items:
                if item["type"] != "LITERAL":
                    if key == "include_dirs":
                        raise CodegenError(f"{module}: nonliteral GN include directory")
                    continue
                path = json.loads(item["value"]).replace("${chip_root}/", prefix)
                base = Path() if path.startswith(prefix) else Path(module)
                path = path.removeprefix(prefix)
                if key == "include_dirs":
                    relative = base / path
                    if (
                        relative.is_absolute()
                        or ".." in relative.parts
                        or any(c in path for c in "$*?[;")
                    ):
                        raise CodegenError(
                            f"{module}: unsafe GN include directory: {path}"
                        )
                    roots = [(str(relative), ())]
                else:
                    owner, _, name = path.partition(":")
                    owner = str(base / owner)
                    if owner not in trees:
                        continue
                    roots = exported(owner, name or Path(owner).name)
                if roots and node["value"] not in ("=", "+="):
                    raise CodegenError(
                        f"{module}: unsupported GN include dependency removal"
                    )
                for root, conditions in roots:
                    yield root, guards + conditions

    return collect
