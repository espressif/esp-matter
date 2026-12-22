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

"""Publication inputs are data, not inferred executions of customer CMake."""

import re
from pathlib import Path

import yaml

from utils.execution import CodegenError
from utils.paths import INPUTS_RELATIVE_PATH

HEADER_SUFFIXES = (
    ".h",
    ".hh",
    ".hpp",
    ".hxx",
    ".inc",
    ".inl",
    ".ipp",
    ".tcc",
    ".tpp",
    ".def",
)
SOURCE_SUFFIXES = (".c", ".cpp", ".cc", ".cxx", ".S")


def load_payload_policy(repository):
    path = repository / INPUTS_RELATIVE_PATH / "payload.yml"
    try:
        policy = yaml.safe_load(path.read_text())
    except (OSError, yaml.YAMLError) as error:
        raise CodegenError(f"Cannot read publication inputs {path}: {error}") from error
    lists = {
        "requirements",
        "source_directories",
        "include_directories",
        "runtime_scopes",
    }
    if not isinstance(policy, dict) or set(policy) != lists | {"property_requirements"}:
        raise CodegenError(f"Unsupported publication inputs: {path}")
    for field in lists:
        if not isinstance(policy[field], list) or any(
            not isinstance(value, str) for value in policy[field]
        ):
            raise CodegenError(f"Publication {field} must be a list of strings")
    properties = policy["property_requirements"]
    if not isinstance(properties, dict):
        raise CodegenError("Publication property_requirements must be a mapping")
    # Component requirements must be literal names, never Kconfig expressions.
    for name in [*policy["requirements"], *properties.values(), *properties]:
        if (
            not isinstance(name, str)
            or not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", name)
            or name.startswith("CONFIG_")
        ):
            raise CodegenError(
                f"Publication requirements cannot depend on CONFIG or expressions: {name!r}"
            )
    return policy


def publication_payload(sdk, prefix, policy, source_inventory, include_roots=()):
    sdk = sdk.resolve()

    def paths(pattern, *, directory=False):
        if (
            not pattern
            or Path(pattern).is_absolute()
            or ".." in Path(pattern).parts
            or any(c in pattern for c in "$;\\")
        ):
            raise CodegenError(f"Unsafe publication path: {pattern!r}")
        candidates = [sdk] if pattern == "." else sdk.glob(pattern)
        matches = sorted(
            p for p in candidates if (p.is_dir() if directory else p.is_file())
        )
        if not matches:
            raise CodegenError(f"Missing publication input: {pattern}")
        for path in matches:
            if not path.resolve().is_relative_to(sdk) or not (
                path.is_dir() if directory else path.is_file()
            ):
                raise CodegenError(f"Invalid publication input: {path}")
        return matches

    sources = {path for relative in source_inventory for path in paths(relative)}
    directories = {
        p
        for pattern in policy["source_directories"]
        for p in paths(pattern, directory=True)
    } | {p.parent for p in sources}
    includes = {
        p
        for pattern in set(policy["include_directories"]).union(include_roots)
        for p in paths(pattern, directory=True)
    }
    for scope in policy["runtime_scopes"]:
        paths(scope)
    scopes = {str(p.relative_to(sdk) / "*.*") for p in directories} | set(
        policy["runtime_scopes"]
    )
    for directory in includes - directories:
        scopes.update(
            str(directory.relative_to(sdk) / f"*{suffix}")
            for suffix in HEADER_SUFFIXES
            if next(directory.glob(f"*{suffix}"), None)
        )
    required = {
        str(p.relative_to(sdk))
        for scope in scopes
        for p in sdk.glob(scope)
        if p.is_file()
    }
    return {
        "requirements": policy["requirements"],
        "property_requirements": policy["property_requirements"],
        "source_directories": sorted(str(p.relative_to(sdk)) for p in directories),
        "include_directories": sorted(str(p.relative_to(sdk)) for p in includes),
        "scopes": sorted(str(prefix / scope) for scope in scopes),
        "required_files": sorted(required),
    }
