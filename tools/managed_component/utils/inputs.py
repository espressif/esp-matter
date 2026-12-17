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

"""Bind validation and publication to Git-visible input bytes, including dirty files."""

import hashlib
import json
import os

from .execution import CodegenError, run


def checkout_inputs(root, *, exclude=()):
    root = root.resolve()
    excluded = [path.resolve() for path in exclude]
    result = {}

    def visit(repository):
        relative = repository.relative_to(root).as_posix()
        result[f"revision:{relative}"] = run(
            ["git", "rev-parse", "HEAD"], cwd=repository
        ).strip()
        # Index membership affects what is published even when file bytes and
        # HEAD do not change (for example, git add of an untracked source).
        names = run(
            ["git", "ls-files", "-z", "--others", "--exclude-standard"], cwd=repository
        ).split("\0")
        for record in run(["git", "ls-files", "-z", "--stage"], cwd=repository).split(
            "\0"
        ):
            if not record:
                continue
            index, name = record.split("\t", 1)
            path = repository / name
            if any(path.is_relative_to(directory) for directory in excluded):
                continue
            mode, blob, stage = index.split()
            result[f"index:{path.relative_to(root)}:{stage}"] = f"{mode} {blob}"
            names.append(name)
        for name in sorted(set(names) - {""}):
            path = repository / name
            if any(path.is_relative_to(directory) for directory in excluded):
                continue
            if path.is_symlink():
                content = os.readlink(path).encode()
                if path.is_file():
                    content += b"\0" + path.read_bytes()
                result[f"file:{path.relative_to(root)}"] = hashlib.sha256(
                    content
                ).hexdigest()
            elif path.is_dir() and (path / ".git").exists():
                visit(path)
            elif path.is_file():
                result[f"file:{path.relative_to(root)}"] = hashlib.sha256(
                    path.read_bytes()
                ).hexdigest()
            # Deleted tracked files remain absent from the snapshot. A later
            # deletion/addition is detected by comparing the complete file set.

    visit(root)
    return result


def input_digest(inputs):
    return hashlib.sha256(json.dumps(inputs, sort_keys=True).encode()).hexdigest()


def verify_checkout_inputs(root, expected, *, exclude=()):
    current = checkout_inputs(root, exclude=exclude)
    changed = sorted(
        name
        for name in expected.keys() | current.keys()
        if expected.get(name) != current.get(name)
    )
    if changed:
        raise CodegenError(
            f"Inputs changed during validation/publication in {root}: {changed[:10]}"
        )


def verify_generated_sources(root, manifest):
    # GN labels are rooted at config/esp32, including its SDK symlink imports.
    for name, expected in manifest["sources"].items():
        path = root / (name[2:] if name.startswith("//") else name)
        if (
            not path.is_file()
            or hashlib.sha256(path.read_bytes()).hexdigest() != expected
        ):
            raise CodegenError(
                f"Generated source input changed; regenerate headers: {name}"
            )
    expected = manifest.get("sdk_input_digest")
    if not expected or input_digest(checkout_inputs(root.parents[1])) != expected:
        raise CodegenError(
            "SDK inputs changed or are unverified; regenerate headers before packaging"
        )
