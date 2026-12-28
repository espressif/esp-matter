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

"""Public CLI failure reports and expected/unexpected error diagnostics."""

import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


INVALID_MATRIX = """\
native_arguments: ''
cases:
  ../escape: ''
applications:
  light_wifi:
    target: esp32c3
"""


class PipelineTest(unittest.TestCase):
    def test_jobs_uses_cpu_default_and_accepts_positive_overrides(self):
        tool = Path(__file__).resolve().parents[1]
        with tempfile.TemporaryDirectory() as temporary:
            invalid = Path(temporary) / "invalid.yml"
            invalid.write_text(INVALID_MATRIX)
            for jobs in (None, 1, 33, 0, -1):
                with self.subTest(jobs=jobs):
                    work = Path(temporary) / str(jobs)
                    command = [
                        sys.executable,
                        str(tool / "pipeline.py"),
                        "--work-dir",
                        str(work),
                        "--headers-only",
                        "--matrix",
                        str(invalid),
                    ]
                    if jobs is not None:
                        command.extend(("--jobs", str(jobs)))
                    result = subprocess.run(command, text=True, capture_output=True)
                    if jobs is not None and jobs < 1:
                        self.assertEqual(result.returncode, 2)
                        self.assertFalse(work.exists())
                    else:
                        self.assertEqual(result.returncode, 1)
                        report = json.loads((work / "report.json").read_text())
                        self.assertEqual(report["failed_stage"], "preflight")
                        self.assertEqual(report["jobs"], jobs or os.cpu_count() or 1)

    def test_preflight_failures_preserve_reports_and_diagnostics(self):
        tool = Path(__file__).resolve().parents[1]
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            invalid = root / "invalid.yml"
            invalid.write_text(INVALID_MATRIX)
            selected = root / "checkout/tools/managed_component/inputs"
            selected.mkdir(parents=True)
            matrix = selected / "validation.yml"
            for mode, exception in (
                ("checkout", None),
                ("override", None),
                ("missing", None),
                ("malformed", None),
                ("type-error", "TypeError"),
                ("key-error", "KeyError"),
                ("runtime-error", "RuntimeError"),
                ("interrupt", "KeyboardInterrupt"),
            ):
                matrix.write_text(
                    "unreadable: [\n"
                    if mode in ("override", "malformed")
                    else INVALID_MATRIX
                )
                if mode == "missing":
                    matrix.unlink()
                work = root / f"{mode}-work"
                arguments = [
                    sys.executable,
                    str(tool / "pipeline.py"),
                    "--repository",
                    str(root / "checkout"),
                    "--headers-only",
                    "--work-dir",
                    str(work),
                ]
                if mode == "override":
                    arguments.extend(("--matrix", str(invalid)))
                unexpected = exception is not None and exception != "KeyboardInterrupt"
                if exception:
                    # Inject an external read failure, independent of the file-reading helper.
                    fault = (
                        "import runpy, sys\n"
                        "def audit(event, args):\n"
                        f"    if event == 'open' and args[0] == {str(matrix)!r}:\n"
                        f"        raise {exception}('injected read failure')\n"
                        "sys.addaudithook(audit)\n"
                        f"sys.path.insert(0, {str(tool)!r})\n"
                        "runpy.run_path(sys.argv.pop(1), run_name='__main__')\n"
                    )
                    arguments[1:1] = ["-c", fault]
                result = subprocess.run(arguments, capture_output=True, text=True)
                self.assertEqual(
                    result.returncode, 130 if exception == "KeyboardInterrupt" else 1
                )
                self.assertEqual("Traceback" in result.stderr, unexpected)
                report = json.loads((work / "report.json").read_text())
                self.assertEqual(report["status"], "failed")
                self.assertEqual(report["failed_stage"], "preflight")
                if mode == "missing":
                    self.assertIn(str(matrix), report["error"])
                elif mode in ("checkout", "override"):
                    self.assertIn("Invalid workspace case name", report["error"])
                elif unexpected:
                    self.assertIn(exception, report["error"])
                self.assertFalse((work / "native-headers").exists())


if __name__ == "__main__":
    unittest.main()
