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

"""Build publication manifests from explicit publisher payloads, not CMake parsing."""

from functools import cache
import os
from pathlib import Path
import re
import shutil

import yaml

from utils.execution import CodegenError, run
from utils.paths import ARTIFACTS_RELATIVE_PATH, INPUTS_RELATIVE_PATH

from .payload import HEADER_SUFFIXES, SOURCE_SUFFIXES


def tracked_payload(repository: Path, files: set[str]) -> list[str]:
    """Select tracked files and the licenses of their owning repositories."""
    owners = {repository}
    for relative in files:
        for parent in (repository / relative).parents:
            if not parent.is_relative_to(repository):
                raise CodegenError(
                    f"Publication source has no repository owner: {relative}"
                )
            if (parent / ".git").exists():
                owners.add(parent)
                break
    licenses = {
        str(path.relative_to(repository))
        for owner in owners
        for pattern in ("LICENSE*", "COPYING*", "NOTICE*")
        for path in owner.glob(pattern)
        if path.is_file()
    }
    tracked = set(
        run(["git", "ls-files", "--recurse-submodules", "-z"], cwd=repository).split(
            "\0"
        )
    )
    return sorted((files | licenses) & tracked)


def sdk_scopes(
    repository: Path,
    prefix: Path,
    declarations: list[str],
    *,
    include_directories: list[str],
    consumers: list[Path],
) -> tuple[list[str], set[str]]:
    """Keep declared optional modules and extend them for native SDK dependencies."""
    scopes = {
        str(Path(pattern))
        for pattern in declarations
        if Path(pattern).is_relative_to(prefix)
    }
    selected = set()
    pending = list(consumers)

    def include(pattern):
        matches = {
            str(path.relative_to(repository))
            for path in repository.glob(pattern)
            if path.is_file()
        }
        pending.extend(repository / relative for relative in matches - selected)
        selected.update(matches)

    @cache
    def sdk_include(path):
        # The checkout is fixed during a scan; includes recur across many units.
        path = path.resolve()
        return path if path.is_relative_to(repository) and path.is_file() else None

    for pattern in sorted(scopes):
        include(str(Path(pattern).relative_to(prefix)))
    # Include roots are search paths, not ownership of every descendant module.
    # Follow literal includes in all conditional branches without interpreting
    # C++ or guessing feature flags. Macro-selected files remain declarations.
    roots = [repository / path for path in include_directories]
    suffixes = set(HEADER_SUFFIXES) | {suffix.lower() for suffix in SOURCE_SUFFIXES}
    scanned = set()
    while pending:
        source = pending.pop()
        if source in scanned or source.suffix.lower() not in suffixes:
            continue
        scanned.add(source)
        for reference in re.findall(
            r'^\s*#\s*include\s*[<"]([^>"\r\n]+)[>"]',
            source.read_text(errors="replace"),
            re.MULTILINE,
        ):
            for root in [source.parent, *roots]:
                path = sdk_include(root / reference)
                if path is None:
                    continue
                relative = str(path.relative_to(repository))
                if relative in selected:
                    continue
                pattern = (
                    str(Path(relative).parent / f"*{path.suffix}")
                    if path.suffix.lower() in HEADER_SUFFIXES
                    else relative
                )
                scopes.add(str(prefix / pattern))
                include(pattern)
    # Ship complete cluster trees; only declared build inputs drive dependency scans.
    for relative in ("src/app/clusters", "zzz_generated/app-common/clusters"):
        directory = repository / relative
        if not directory.is_dir():
            continue
        cluster_scope = prefix / relative
        scopes = {
            scope for scope in scopes if not Path(scope).is_relative_to(cluster_scope)
        }
        scopes.add(str(cluster_scope / "**/*"))
        selected.update(
            str(path.relative_to(repository))
            for path in directory.rglob("*")
            if path.is_file()
        )
    return sorted(scopes), selected


def generate_manifest(
    stage: Path,
    files: set[str],
    repository: Path,
    *,
    scopes: list[str],
) -> list[str]:
    """Append compact file rules to checkout metadata for a closed staging tree."""
    descriptor = stage / "idf_component.yml"
    # The manifest is generated output, never a staged metadata input.
    files = files - {descriptor.name}
    pending = [Path("Kconfig")] if "Kconfig" in files else []
    seen = set()
    while pending:
        source = pending.pop()
        if source in seen:
            continue
        seen.add(source)
        for directive, reference in re.findall(
            r'^\s*(source|rsource|osource|orsource)\s+"([^"]+)"',
            (stage / source).read_text(),
            re.MULTILINE,
        ):
            if "$" in reference:
                raise CodegenError(
                    f"Dynamic Kconfig publication dependency: {source}: {reference}"
                )
            path = (
                source.parent / reference
                if directive in {"rsource", "orsource"}
                else Path(reference)
            )
            path = Path(os.path.normpath(path))
            if path.is_absolute() or ".." in path.parts:
                raise CodegenError(f"Unsafe Kconfig publication dependency: {path}")
            if not (stage / path).is_file() and (repository / path).is_file():
                (stage / path).parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(repository / path, stage / path)
            if not (stage / path).is_file():
                if directive in {"osource", "orsource"}:
                    continue
                raise CodegenError(f"Missing Kconfig publication dependency: {path}")
            files.add(str(path))
            pending.append(path)
    for relative in files:
        path = Path(relative)
        if (
            path.is_absolute()
            or ".." in path.parts
            or any(character in relative for character in "*?[")
        ):
            raise CodegenError(f"Unsafe publication include path: {relative}")
        if path.is_relative_to("tools") and not path.is_relative_to(
            ARTIFACTS_RELATIVE_PATH
        ):
            raise CodegenError(
                f"Publisher-only file selected for publication: {relative}"
            )
        if not (stage / path).is_file():
            raise CodegenError(f"Missing selected publication file: {relative}")
    if any(path.is_symlink() for path in stage.rglob("*")):
        raise CodegenError("Publication staging tree contains source-tree symlinks")
    staged = {
        str(path.relative_to(stage)) for path in stage.rglob("*") if path.is_file()
    }
    unexpected = staged - files - {descriptor.name}
    if unexpected:
        raise CodegenError(
            f"Unselected files in publication staging tree: {sorted(unexpected)}"
        )
    base_path = repository / INPUTS_RELATIVE_PATH / "idf_component_base.yml"
    base_text = base_path.read_text()
    metadata = yaml.safe_load(base_text)
    if not isinstance(metadata, dict) or "files" in metadata:
        raise CodegenError(
            f"Manifest base must be a YAML mapping without a 'files' section: {base_path}"
        )
    includes = set(scopes)
    owned_trees = (Path("components"), ARTIFACTS_RELATIVE_PATH)
    for tree in owned_trees:
        if any(Path(relative).is_relative_to(tree) for relative in files):
            includes.add(str(tree / "**/*"))
    covered = {
        str(path.relative_to(stage))
        for pattern in includes
        for path in stage.glob(pattern)
        if path.is_file()
    }
    # Keep isolated payload files explicit. Includes override the default deny.
    includes.update(files - covered)
    file_rules = {"files": {"include": sorted(includes), "exclude": ["**/*"]}}
    text = base_text + ("" if base_text.endswith("\n") else "\n")
    text += yaml.safe_dump(file_rules, sort_keys=False)
    if yaml.safe_load(text) != metadata | file_rules:
        raise CodegenError(f"Appending file rules changed base metadata: {base_path}")
    descriptor.write_text(text)
    return sorted(files | {descriptor.name})
