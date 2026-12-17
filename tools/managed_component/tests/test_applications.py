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

"""Preserve real examples while isolating validation dependency overrides."""

import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import yaml

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from utils.execution import CodegenError
from utils.paths import REPOSITORY
from validation.applications import build_application, prepare_application


class ApplicationWorkspaceTest(unittest.TestCase):
    def test_preserves_examples_and_isolates_dependency_and_support_edits(self):
        example = "bridge_apps/esp-now_bridge_light"
        original = REPOSITORY / "examples" / example
        cmake = (original / "CMakeLists.txt").read_bytes()
        manifest = (original / "main/idf_component.yml").read_bytes()
        with tempfile.TemporaryDirectory() as temporary:
            work = Path(temporary)
            package = work / "candidate"
            native, native_root = prepare_application(
                "bridge", {"example": example}, package, work, native=True
            )
            managed, managed_root = prepare_application(
                "bridge", {"example": example}, package, work
            )
            self.assertEqual(native_root, REPOSITORY)
            self.assertEqual((native / "main/idf_component.yml").read_bytes(), manifest)
            expected = yaml.safe_load(manifest)
            expected.setdefault("dependencies", {})["espressif/esp_matter"] = {
                "override_path": str(package)
            }
            self.assertEqual(
                yaml.safe_load((managed / "main/idf_component.yml").read_text()),
                expected,
            )
            # Support is writable per case, not shared with native builds or the SDK.
            helper = Path("examples/common/utils/common_macros.h")
            source = (REPOSITORY / helper).read_bytes()
            (managed_root / helper).write_text("case-local edit\n")
            self.assertEqual((native_root / helper).read_bytes(), source)
            self.assertEqual((original / "CMakeLists.txt").read_bytes(), cmake)
            self.assertEqual(
                (original / "main/idf_component.yml").read_bytes(), manifest
            )

    def test_example_paths_cannot_escape_the_workspace(self):
        with tempfile.TemporaryDirectory() as temporary:
            work = Path(temporary)
            for example in ("../light", "/light"):
                with self.subTest(example=example), self.assertRaises(CodegenError):
                    prepare_application(
                        "invalid", {"example": example}, work / "candidate", work
                    )
            self.assertEqual(list(work.iterdir()), [])


class ApplicationComponentTest(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.work = Path(temporary.name)
        self.repository = self.work / "checkout"
        self.package = self.work / "candidate"
        self.project = self.work / "application"
        (self.project / "build").mkdir(parents=True)
        self.sdk_components = [
            self.repository / "components/esp_matter",
            self.repository
            / "connectedhomeip/connectedhomeip/config/esp32/components/chip",
        ]

    def build(self, component_paths, *, native=False):
        for path in component_paths:
            path.mkdir(parents=True, exist_ok=True)
        (self.project / "build/project_description.json").write_text(
            json.dumps({"build_component_paths": list(map(str, component_paths))})
        )
        # Exercise the real metadata checks without invoking a compiler per rejection case.
        with patch(
            "validation.applications.subprocess.run",
            return_value=subprocess.CompletedProcess([], 0),
        ):
            return build_application(
                "probe",
                {"target": "esp32c3", "defaults": []},
                self.project,
                self.package,
                1,
                esp_matter_path=self.repository,
                repository=self.repository,
                native=native,
            )

    def test_native_build_accepts_upstream_chip_without_local_wrapper(self):
        result = self.build(self.sdk_components, native=True)
        self.assertTrue(result["passed"])
        self.assertIsNone(result["candidate_resolved"])

    def test_native_build_requires_both_sdk_components(self):
        for component in self.sdk_components:
            with self.subTest(component=component), self.assertRaises(CodegenError):
                self.build([component], native=True)

    def test_native_build_rejects_local_chip_and_managed_candidate(self):
        wrapper = self.repository / "components/chip"
        for paths in (
            [self.sdk_components[0], wrapper],
            [*self.sdk_components, wrapper],
            [*self.sdk_components, self.package],
        ):
            with self.subTest(paths=paths), self.assertRaises(CodegenError):
                self.build(paths, native=True)

    def test_managed_build_accepts_the_candidate(self):
        result = self.build([self.package])
        self.assertTrue(result["passed"])
        self.assertTrue(result["candidate_resolved"])

    def test_managed_build_must_discover_the_candidate(self):
        with self.assertRaises(CodegenError):
            self.build([])

    def test_managed_build_rejects_sdk_matter_components(self):
        components = self.sdk_components + [self.repository / "components/chip"]
        for component in components:
            with self.subTest(component=component), self.assertRaises(CodegenError):
                self.build([self.package, component])


if __name__ == "__main__":
    unittest.main()
