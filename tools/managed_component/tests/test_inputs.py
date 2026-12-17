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

"""Input consistency at Git/submodule and generated-to-publisher boundaries."""

import hashlib
import os
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from utils.execution import CodegenError, run
from utils.inputs import (
    checkout_inputs,
    input_digest,
    verify_checkout_inputs,
    verify_generated_sources,
)


def commit(root):
    run(["git", "add", "--all"], cwd=root)
    run(
        [
            "git",
            "-c",
            "user.name=Pipeline Test",
            "-c",
            "user.email=pipeline@example.invalid",
            "commit",
            "-qm",
            "Input fixture",
            "--allow-empty",
        ],
        cwd=root,
    )


class InputConsistencyTest(unittest.TestCase):
    def test_tracks_dirty_untracked_and_submodule_inputs_not_build_outputs(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary) / "checkout"
            module = Path(temporary) / "module"
            root.mkdir()
            module.mkdir()
            for path in (root, module):
                run(["git", "init", "-q"], cwd=path)
                (path / "input.h").write_text("before\n")
                commit(path)
            run(
                [
                    "git",
                    "-c",
                    "protocol.file.allow=always",
                    "submodule",
                    "add",
                    "-q",
                    str(module),
                    "nested",
                ],
                cwd=root,
            )
            (root / "self").symlink_to(".", target_is_directory=True)
            commit(root)
            work = root / "work"
            before = checkout_inputs(root, exclude=(work,))
            work.mkdir()
            (work / "output.h").write_text("generated")
            verify_checkout_inputs(root, before, exclude=(work,))
            for path in (root / "input.h", root / "nested/input.h"):
                original = path.read_bytes()
                stat = path.stat()
                path.write_bytes(b"after!\n")
                os.utime(path, ns=(stat.st_atime_ns, stat.st_mtime_ns))
                with self.assertRaisesRegex(CodegenError, "Inputs changed"):
                    verify_checkout_inputs(root, before, exclude=(work,))
                path.write_bytes(original)
            extra = root / "nested/extra.h"
            extra.write_text("new input")
            with self.assertRaisesRegex(CodegenError, "extra.h"):
                verify_checkout_inputs(root, before, exclude=(work,))
            untracked = checkout_inputs(root, exclude=(work,))
            run(["git", "add", "extra.h"], cwd=root / "nested")
            with self.assertRaisesRegex(CodegenError, "index:.*extra.h"):
                verify_checkout_inputs(root, untracked, exclude=(work,))
            run(["git", "reset", "-q", "HEAD", "--", "extra.h"], cwd=root / "nested")
            extra.unlink()
            (root / "input.h").unlink()
            with self.assertRaisesRegex(CodegenError, "input.h"):
                verify_checkout_inputs(root, before, exclude=(work,))

    def test_rejects_stale_generated_sources_and_sdk_revision(self):
        with tempfile.TemporaryDirectory() as temporary:
            sdk = Path(temporary)
            root = sdk / "config/esp32"
            root.mkdir(parents=True)
            build = root / "BUILD.gn"
            build.write_text("declare_args() { feature = false }\n")
            implementation = sdk / "implementation.cpp"
            implementation.write_text("int value = 0;\n")
            run(["git", "init", "-q"], cwd=sdk)
            commit(sdk)
            manifest = {
                "sources": {
                    "//BUILD.gn": hashlib.sha256(build.read_bytes()).hexdigest()
                },
                "sdk_input_digest": input_digest(checkout_inputs(sdk)),
            }
            verify_generated_sources(root, manifest)
            implementation.write_text("int value = 1;\n")
            with self.assertRaisesRegex(CodegenError, "SDK inputs changed"):
                verify_generated_sources(root, manifest)
            implementation.write_text("int value = 0;\n")
            original = build.read_text()
            build.write_text("declare_args() { feature = true }\n")
            with self.assertRaisesRegex(CodegenError, "Generated source input changed"):
                verify_generated_sources(root, manifest)
            build.write_text(original)
            commit(sdk)
            with self.assertRaisesRegex(CodegenError, "SDK inputs changed"):
                verify_generated_sources(root, manifest)


if __name__ == "__main__":
    unittest.main()
