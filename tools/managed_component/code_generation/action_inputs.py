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

"""Discover header-action resources from declared inputs and publisher execution."""

import json
from pathlib import Path
import sys
import tempfile

from utils.execution import CodegenError, run


# Runs only on the publisher. Audit reads supplement incomplete GN inputs;
# nothing from the source directory is bundled merely because it is adjacent.
PROBE = """
import json, os, runpy, sys
from pathlib import Path
script, repository, record, arguments = sys.argv[1:]
repository = Path(repository)
reads = set()
def opened(event, values):
    if event != 'open' or not isinstance(values[0], (str, bytes)):
        return
    if values[2] & os.O_WRONLY:  # codespell:ignore wronly
        return
    path = Path(os.fsdecode(values[0])).resolve()
    if path.is_relative_to(repository):
        reads.add(str(path))
sys.addaudithook(opened)
sys.argv = [script] + json.loads(arguments)
try:
    runpy.run_path(script, run_name='__main__')
except SystemExit as error:
    if error.code not in (None, 0):
        raise
Path(record).write_text(json.dumps(sorted(reads)))
"""


def action_inputs(root: Path, script: Path, action: dict, build: Path) -> list[Path]:
    repository = Path(
        run(["git", "rev-parse", "--show-toplevel"], cwd=script.parent).strip()
    )
    tracked = set(run(["git", "ls-files", "-z"], cwd=repository).split("\0"))
    with tempfile.TemporaryDirectory(
        prefix=".managed-header-inputs-", dir=build
    ) as temporary:
        workspace = Path(temporary)
        for output in action["outputs"]:
            try:
                relative = Path(output).relative_to(build)
            except ValueError as error:
                raise CodegenError(
                    f"Header action output is outside its build directory: {output}"
                ) from error
            (workspace / relative).parent.mkdir(parents=True, exist_ok=True)
        record = workspace / "reads.json"
        run(
            [
                sys.executable,
                "-c",
                PROBE,
                str(script),
                str(repository),
                str(record),
                json.dumps(action.get("args", [])),
            ],
            cwd=workspace,
        )
        resources = {Path(path) for path in json.loads(record.read_text())} | {script}
    for source in action.get("inputs", []):
        if not source.startswith("//"):
            raise CodegenError(
                f"Expected a repository-relative GN action input: {source}"
            )
        resources.add((root / source[2:]).resolve())
    for resource in resources:
        if not resource.is_relative_to(script.parent):
            raise CodegenError(
                f"Header action input requires cross-directory bundling: {resource}"
            )
        if (
            str(resource.relative_to(repository)) not in tracked
            or not resource.is_file()
        ):
            raise CodegenError(
                f"Header action read an untracked or missing resource: {resource}"
            )
    return sorted(resources)
