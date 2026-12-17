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

"""Exercise header/ABI comparison against real compiler and nm outputs."""

from pathlib import Path
import shutil
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from utils.execution import CodegenError, run
from validation.compare import compare_applications, static_ram_bytes


FIXTURES = Path(__file__).resolve().parent / "fixtures/compare"


class ComparisonTest(unittest.TestCase):
    def test_static_ram_counts_only_internal_regions(self):
        layout = [
            {"name": "Flash Code", "used": 4096},
            {"name": "External RAM", "used": 2048},
            {"name": "RTC FAST", "used": 128},
        ]
        with self.assertRaisesRegex(CodegenError, "No internal RAM"):
            static_ram_bytes(layout)
        layout.extend(
            [
                {"name": "DRAM", "used": 1024},
                {"name": "IRAM", "used": 512},
                {"name": "DIRAM", "used": 256},
            ]
        )
        self.assertEqual(static_ram_bytes(layout), 1792)

    def test_rejects_unmodeled_native_headers(self):
        with tempfile.TemporaryDirectory() as temporary:
            native, managed = [Path(temporary) / name for name in ("native", "managed")]
            for project in (native, managed):
                include = project / "build/esp-idf/chip/gen/include"
                include.mkdir(parents=True)
                (include / "Config.h").touch()
            (native / "build/esp-idf/chip/gen/include/NativeHelper.h").touch()
            with self.assertRaisesRegex(CodegenError, "NativeHelper.h"):
                compare_applications(native, managed, ["Config.h"], "nm")

    def test_reports_header_and_strong_symbol_drift(self):
        cc, nm = shutil.which("cc"), shutil.which("nm")
        self.assertTrue(
            cc and nm, "Compiler and nm are required for the comparison contract test"
        )
        with tempfile.TemporaryDirectory() as temporary:
            projects = [Path(temporary) / name for name in ("native", "managed")]
            for project in projects:
                include = project / "build/esp-idf/chip/gen/include"
                include.mkdir(parents=True)
                (include / "Config.h").write_text("#define FEATURE 1\n")
                source = project / "app.c"
                shutil.copyfile(FIXTURES / "app.c", source)
                # A section-relative linker boundary is NOTYPE, not an API.
                linker_flags = (
                    ["-Wl,--defsym,fixture_boundary=ADDR(.data)"]
                    if project == projects[1]
                    else []
                )
                run(
                    [
                        cc,
                        str(source),
                        *linker_flags,
                        "-o",
                        str(project / "build/app.elf"),
                    ]
                )
            result = compare_applications(*projects, ["Config.h"], nm)
            self.assertTrue(result["passed"])
            for project in projects:
                config = project / "project_config.h"
                config.write_text("#define PROJECT_FEATURE 1\n")
                (project / "build/esp-idf/chip/gen/include/Config.h").write_text(
                    f"#define CHIP_PROJECT_CONFIG_INCLUDE <{config}>\n"
                )
            result = compare_applications(*projects, ["Config.h"], nm)
            self.assertTrue(result["passed"])
            self.assertIn("Config.h", result["verified_project_include_relocations"])
            (projects[1] / "project_config.h").write_text("#define PROJECT_FEATURE 0\n")
            self.assertFalse(
                compare_applications(*projects, ["Config.h"], nm)["passed"]
            )
            for project in projects:
                (project / "build/esp-idf/chip/gen/include/Config.h").write_text(
                    "#define FEATURE 1\n"
                )
            # Thread can use platform mDNS: a shipped but unused MinMdns header
            # has no native counterpart and must not invalidate the comparison.
            extra = projects[1] / "build/esp-idf/chip/gen/include/Unused.h"
            extra.write_text("#define UNUSED 1\n")
            result = compare_applications(*projects, ["Config.h", "Unused.h"], nm)
            self.assertTrue(result["passed"])
            self.assertEqual(result["managed_extra_headers"], ["Unused.h"])
            extra.unlink()
            managed = projects[1]
            (managed / "build/esp-idf/chip/gen/include/Config.h").write_text(
                "#define FEATURE 0\n"
            )
            self.assertFalse(
                compare_applications(*projects, ["Config.h"], nm)["passed"]
            )
            (managed / "build/esp-idf/chip/gen/include/Config.h").write_text(
                "#define FEATURE 1\n"
            )
            run(
                [
                    cc,
                    "-DEXTRA_API",
                    str(managed / "app.c"),
                    "-o",
                    str(managed / "build/app.elf"),
                ]
            )
            for pair, difference in (
                (projects, "managed_only_symbols"),
                (projects[::-1], "native_only_symbols"),
            ):
                result = compare_applications(*pair, ["Config.h"], nm)
                self.assertFalse(result["passed"])
                self.assertEqual(
                    set(result[difference]), {"extra_api", "extra_data", "extra_tls"}
                )


if __name__ == "__main__":
    unittest.main()
