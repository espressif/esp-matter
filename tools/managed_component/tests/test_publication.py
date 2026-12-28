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

"""Publication contract tests against native CMake and the official local packer."""

import hashlib
from pathlib import Path
import shutil
import tarfile
import tempfile
import unittest
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import yaml

from code_generation.sdk_bridge import sdk_config_bridge
from code_generation.sources import source_jobs
from utils.cmake import (
    cmake_statements,
    cmake_text,
    parse_cmake,
    quote,
    render_template,
)
from utils.execution import CodegenError, run
from publication.payload import load_payload_policy, publication_payload
from code_generation.gn_profile import (
    bridge_argument_writes,
    profile_constants,
    profile_domains,
)
from publication.manifest import generate_manifest, sdk_scopes, tracked_payload
from publication.package import sdk_declarations
from utils.paths import ARTIFACTS_RELATIVE_PATH, INPUTS_RELATIVE_PATH, TOOL_DIRECTORY


FIXTURES = Path(__file__).resolve().parent / "fixtures/publication"


class PublicationTest(unittest.TestCase):
    def test_source_inventory_uses_the_supplied_checkout_policy(self):
        with tempfile.TemporaryDirectory() as temporary:
            repository = Path(temporary)
            sdk = repository / "connectedhomeip/connectedhomeip"
            module = sdk / "src/branch"
            module.mkdir(parents=True)
            shutil.copyfile(FIXTURES / "source_policy.gn", module / "BUILD.gn")
            (module / "selected.cpp").write_text(
                "#if FEATURE\n#include <nested/provider.h>\n"
                '#elif __has_include(<nested/provider.h>)\n#error "Inactive include leaked"\n#endif\n'
            )
            provider = sdk / "src/provider"
            (provider / "public/nested").mkdir(parents=True)
            (provider / "public/nested/provider.h").touch()
            (provider / "BUILD.gn").write_text(
                'config("exports") { include_dirs = [ "public" ] }\n'
                'source_set("headers") { public_configs = [ ":exports" ] }\n'
            )
            (module / "excluded.cpp").write_text(
                '#error "Excluded source was compiled"\n'
            )
            inputs = repository / INPUTS_RELATIVE_PATH
            inputs.mkdir(parents=True)
            policy = inputs / "sources.yml"
            policy.write_text(
                "branch_sources:\n- module: src/branch\n  exclude_targets: [excluded]\n- src/provider\n"
            )
            functions, selections, hashes, _ = source_jobs(
                sdk / "config/esp32",
                "gn",
                {"feature": {"type": "bool"}},
                {"chip_root": "//third_party/connectedhomeip"},
                policy,
                {},
            )
            self.assertEqual(
                [
                    path
                    for entries in selections.values()
                    for entry in entries
                    for path in entry["paths"]
                ],
                ["src/branch/selected.cpp"],
            )
            self.assertEqual(
                hashes[str(policy)], hashlib.sha256(policy.read_bytes()).hexdigest()
            )
            roots = selections["branch_sources"][0]["include_dirs"]
            self.assertEqual(roots, ["src/provider/public"])
            _, selected = sdk_scopes(
                sdk,
                Path("sdk"),
                ["sdk/src/branch/*.cpp"],
                include_directories=roots,
                consumers=[],
            )
            self.assertIn("src/provider/public/nested/provider.h", selected)
            (repository / "chip_config.cmake").write_text(
                render_template(
                    "chip_config.cmake.jinja",
                    {
                        "functions": functions,
                        "profile": {},
                        "domains": {},
                        "resolver_lines": [],
                        "writer": False,
                    },
                )
            )
            (repository / "sources.cmake").write_text(
                render_template(
                    "sources.cmake.jinja",
                    {
                        "groups": selections,
                        "sdk_prefix": "//third_party/connectedhomeip/",
                    },
                )
            )
            (repository / "CMakeLists.txt").write_text(
                "cmake_minimum_required(VERSION 3.20)\nproject(policy_probe CXX)\n"
                f"set(MATTER_SDK_PATH {quote(str(sdk))})\n"
                'include("${CMAKE_CURRENT_LIST_DIR}/chip_config.cmake")\n'
                'include("${CMAKE_CURRENT_LIST_DIR}/sources.cmake")\n'
                "managed_component_gn_sources(branch_sources)\n"
                "add_library(probe STATIC ${SRCS_LIST})\n"
                "target_compile_definitions(probe PRIVATE FEATURE=$<BOOL:${MC_GN_feature}>)\n"
            )
            for feature in ("false", "true"):
                build = repository / feature
                run(
                    [
                        "cmake",
                        "-S",
                        str(repository),
                        "-B",
                        str(build),
                        "-G",
                        "Ninja",
                        f"-DMC_GN_feature={feature}",
                    ]
                )
                run(["cmake", "--build", str(build)])

    def test_native_sdk_registration_keeps_sources_options_and_caller_context(self):
        with tempfile.TemporaryDirectory(prefix="native sdk ") as temporary:
            root = Path(temporary)
            component = root / "components/sample"
            component.mkdir(parents=True)
            shutil.copyfile(
                FIXTURES / "sdk_registration.cmake", component / "CMakeLists.txt"
            )
            (component / "component.c").touch()
            (root / "sdk_declarations.cmake").write_text(
                render_template(
                    "sdk_declarations.cmake.jinja",
                    {
                        "sdk_declarations": {
                            "sample": sdk_declarations(component / "CMakeLists.txt")
                        }
                    },
                )
            )
            shutil.copyfile(FIXTURES / "sdk_consumer.cmake", root / "CMakeLists.txt")
            (root / "sdk_components.cmake").write_text(
                render_template(
                    "sdk_components.cmake.jinja",
                    {"sdk_components": ("sample",), "artifacts_directory": "."},
                )
            )
            for explicit in ("ON", "OFF"):
                run(
                    [
                        "cmake",
                        "-S",
                        str(root),
                        "-B",
                        str(root / explicit),
                        f"-DCONFIG_EXPLICIT_FILES={explicit}",
                        "-DCMAKE_BUILD_EARLY_EXPANSION=TRUE",
                    ]
                )

    def test_sdk_bridge_survives_formatting_and_comment_changes(self):
        sdk = TOOL_DIRECTORY.parents[1] / "connectedhomeip/connectedhomeip"
        upstream = (sdk / "config/esp32/components/chip/CMakeLists.txt").read_text()
        tree = parse_cmake(upstream)
        registration = next(
            node
            for node in cmake_statements(tree)
            if node.get_funname() == "idf_component_register"
        )
        index = tree.children.index(registration)
        tree.children[index:index] = parse_cmake(
            "set(CONFIG_ENABLE_OTA_REQUESTOR ON)\n"
        ).children
        upstream = cmake_text(tree)
        for command in cmake_statements(tree):
            command.funnode.token.spelling = command.get_funname().upper() + "   "
        reformatted = (
            "# set(chip_gn_args ignored) idf_component_register(\n" + cmake_text(tree)
        )
        arguments = {
            "chip_device_platform": {
                "current": {"file": "//args.gni", "value": '"esp32"'}
            }
        }
        metadata = []
        for source in (upstream, reformatted):
            writes = bridge_argument_writes(source)
            metadata.append(
                (
                    profile_constants(arguments, writes),
                    profile_domains(arguments, writes),
                )
            )
        self.assertEqual(metadata[0], metadata[1])
        self.assertEqual(
            metadata[0], ({}, {"chip_device_platform": ["esp32", "external"]})
        )
        for destination in ("chip_gn_args", '"chip_gn_args"', "[[chip_gn_args]]"):
            with self.assertRaisesRegex(CodegenError, "Unrecognized write"):
                bridge_argument_writes(
                    upstream
                    + f'\nstring(APPEND {destination} "chip_device_platform = wrong\\n")\n'
                )
        with self.assertRaisesRegex(CodegenError, "Unsupported SDK GN argument call"):
            bridge_argument_writes(
                'chip_gn_arg_append("chip_device_platform" "external")'
            )
        with tempfile.TemporaryDirectory() as temporary:
            work = Path(temporary)
            artifacts = work / "artifacts"
            artifacts.mkdir()
            project = work / "project"
            project.mkdir()
            shutil.copyfile(
                FIXTURES / "bridge_consumer.cmake", project / "CMakeLists.txt"
            )
            outputs = []
            for source in (upstream, reformatted):
                (artifacts / "sdkconfig_bridge.cmake").write_text(
                    sdk_config_bridge(source)
                )
                run(
                    [
                        "cmake",
                        f"-DBRIDGE={artifacts}",
                        f"-DMATTER_SDK_PATH={sdk}",
                        "-S",
                        str(project),
                        "-B",
                        str(work / "build"),
                    ],
                    cwd=work,
                )
                arguments = (work / "build/args.gn").read_text()
                self.assertIn("chip_enable_ota_requestor = true\n", arguments)
                outputs.append(arguments)
            self.assertEqual(outputs[0], outputs[1])

    def test_kconfig_cannot_change_component_requirements(self):
        with tempfile.TemporaryDirectory() as temporary:
            work = Path(temporary)
            shutil.copytree(FIXTURES / "inputs", work / INPUTS_RELATIVE_PATH)
            policy = load_payload_policy(work)
            (work / "CMakeLists.txt").write_text(
                render_template(
                    "component.cmake.jinja",
                    {
                        "source_policy": (FIXTURES / "requirements.cmake").read_text(),
                        "sdk_integration": "",
                        "artifacts_directory": ".",
                        "requirements": policy["requirements"],
                        "property_requirements": policy["property_requirements"],
                    },
                )
            )
            for feature, fallback, rainmaker in (
                ("OFF", "OFF", "OFF"),
                ("ON", "OFF", "OFF"),
                ("ON", "ON", "ON"),
            ):
                run(
                    [
                        "cmake",
                        f"-DCOMPONENT={work}",
                        f"-DCONFIG_FEATURE={feature}",
                        f"-DCONFIG_FALLBACK={fallback}",
                        f"-DENABLE_RAINMAKER={rainmaker}",
                        "-P",
                        str(FIXTURES / "requirements_consumer.cmake"),
                    ],
                    cwd=work,
                )
                required = (work / "requirements.txt").read_text().split(";")
                self.assertNotIn("json", required)
                self.assertEqual("esp_rainmaker" in required, rainmaker == "ON")
                self.assertIn("freertos", required)
            policy["requirements"].append("${CONFIG_FEATURE}")
            (work / INPUTS_RELATIVE_PATH / "payload.yml").write_text(
                yaml.safe_dump(policy)
            )
            with self.assertRaisesRegex(CodegenError, "requirements.*CONFIG"):
                load_payload_policy(work)

    def test_module_scopes_keep_optional_code_without_unrelated_sdk_trees(self):
        with tempfile.TemporaryDirectory() as temporary:
            work = Path(temporary)
            repository = work / "sdk"
            inputs = work / INPUTS_RELATIVE_PATH
            shutil.copytree(FIXTURES / "inputs", inputs)
            sdk_files = {
                "LICENSE": "SDK license\n",
                "component/only.h": "int component_only_feature(void);\n",
                "module/probe.c": '#include "public.h"\n',
                "module/include/public.h": (
                    '#if CONFIG_FEATURE\n#include "detail/feature.h"\n#endif\n'
                    "int optional_feature(void);\n"
                ),
                "module/include/detail/feature.h": "int feature_debug(void);\n",
                "fallback/probe.c": "int optional_feature(void) { return 42; }\n",
                "runtime/support.cmake": 'message(STATUS "Runtime support loaded")\n',
                "src/app/clusters/sample/probe.c": "int cluster_probe;\n",
                "src/app/clusters/sample/optional.h": "int optional_cluster;\n",
                "src/app/clusters/sample/unrelated.c": "int unrelated_cluster;\n",
                "zzz_generated/app-common/clusters/optional/Enums.h": "enum { VALUE };\n",
            }
            excluded = {"module/include/tests/private.h": "int unrelated_api_test;\n"}
            for path, content in (sdk_files | excluded).items():
                source = repository / path
                source.parent.mkdir(parents=True, exist_ok=True)
                source.write_text(content)
            (work / "Kconfig").write_text('rsource "Kconfig.options"\n')
            (work / "Kconfig.options").write_text(
                'config FEATURE\n    bool "Feature"\n'
            )
            run(["git", "init", "-q"], cwd=repository)
            run(["git", "add", "--all"], cwd=repository)
            prefix = Path("connectedhomeip/connectedhomeip")
            coverage = publication_payload(
                repository,
                prefix,
                load_payload_policy(work),
                {"src/app/clusters/sample/probe.c"},
            )
            consumer = work / "component.c"
            consumer.write_text("#include <component/only.h>\nint component(void);\n")
            scopes, selected = sdk_scopes(
                repository,
                prefix,
                coverage["scopes"],
                include_directories=coverage["include_directories"],
                consumers=[consumer],
            )
            selection = tracked_payload(repository, selected)
            stage = work / "payload"
            payload = set()
            for relative in selection:
                destination = stage / prefix / relative
                destination.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(repository / relative, destination)
                payload.add(str(destination.relative_to(stage)))
            shutil.copyfile(work / "Kconfig", stage / "Kconfig")
            payload.add("Kconfig")
            component = Path("components/example/component.c")
            (stage / component).parent.mkdir(parents=True)
            shutil.copyfile(consumer, stage / component)
            payload.add(str(component))
            artifact = ARTIFACTS_RELATIVE_PATH / "include/only.h"
            (stage / artifact).parent.mkdir(parents=True)
            shutil.copyfile(repository / "component/only.h", stage / artifact)
            payload.add(str(artifact))
            base = inputs / "idf_component_base.yml"
            base_text = base.read_text()
            metadata = yaml.safe_load(base_text)
            stale = {"version": "99.0.0", "files": {"include": ["unrelated/**/*"]}}
            for descriptor in (work / "idf_component.yml", stage / "idf_component.yml"):
                descriptor.write_text(yaml.safe_dump(stale))
            payload.add("idf_component.yml")
            generate_manifest(stage, payload, work, scopes=scopes)
            descriptor = stage / "idf_component.yml"
            first = descriptor.read_bytes()
            self.assertTrue(first.decode().startswith(base_text))
            generate_manifest(stage, payload, work, scopes=scopes)
            self.assertEqual(descriptor.read_bytes(), first)
            generated = yaml.safe_load((stage / "idf_component.yml").read_text())
            self.assertIn(
                str(prefix / "src/app/clusters/**/*"), generated["files"]["include"]
            )
            self.assertEqual(
                {k: v for k, v in generated.items() if k != "files"},
                {k: v for k, v in metadata.items() if k != "files"},
            )
            base.write_text(base_text.rstrip("\n"))
            generate_manifest(stage, payload, work, scopes=scopes)
            self.assertEqual(yaml.safe_load(descriptor.read_text()), generated)
            for invalid in ("[]\n", base_text + "files: {}\n", base_text + "...\n"):
                base.write_text(invalid)
                with self.assertRaises((CodegenError, yaml.YAMLError)):
                    generate_manifest(stage, payload, work, scopes=scopes)
            base.write_text(base_text)
            publisher = Path("tools/managed_component/pipeline.py")
            shutil.copyfile(TOOL_DIRECTORY / "pipeline.py", stage / publisher)
            with self.assertRaisesRegex(CodegenError, "Unselected files"):
                generate_manifest(stage, payload, work, scopes=scopes)
            with self.assertRaisesRegex(CodegenError, "Publisher-only file"):
                generate_manifest(stage, payload | {str(publisher)}, work, scopes=scopes)
            (stage / publisher).unlink()
            link = stage / "sdk-link"
            link.symlink_to(repository, target_is_directory=True)
            with self.assertRaisesRegex(CodegenError, "symlinks"):
                generate_manifest(stage, payload, work, scopes=scopes)
            link.unlink()
            # These checkout-only paths are outside the generated publication scopes.
            shutil.copyfile(TOOL_DIRECTORY / "pipeline.py", stage / publisher)
            unrelated = stage / prefix / next(iter(excluded))
            unrelated.parent.mkdir(parents=True)
            unrelated.touch()
            dist = work / "dist"
            run(
                [
                    "compote",
                    "component",
                    "pack",
                    "--name",
                    "payload",
                    "--project-dir",
                    str(stage),
                    "--dest-dir",
                    str(dist),
                ]
            )
            with tarfile.open(next(dist.glob("*.tgz")), "r:gz") as packed:
                members = {
                    str(Path(m.name)): m for m in packed.getmembers() if m.isfile()
                }
                self.assertEqual(
                    set(members),
                    {str(prefix / path) for path in sdk_files}
                    | {
                        str(component),
                        str(artifact),
                        "Kconfig",
                        "Kconfig.options",
                        "idf_component.yml",
                    },
                )
                packed_metadata = yaml.safe_load(
                    packed.extractfile(members["idf_component.yml"]).read()
                )
                self.assertEqual(packed_metadata, generated)
                extracted = work / "extracted"
                packed.extractall(extracted, filter="data")
                run(
                    [
                        "cmake",
                        "-P",
                        str(extracted / prefix / "runtime/support.cmake"),
                    ]
                )
                cc = shutil.which("cc")
                self.assertIsNotNone(cc)
                for feature in (0, 1):
                    run(
                        [
                            cc,
                            "-fsyntax-only",
                            f"-DCONFIG_FEATURE={feature}",
                            "-I",
                            str(extracted / prefix),
                            "-I",
                            str(extracted / prefix / "module/include"),
                            str(extracted / prefix / "module/probe.c"),
                            str(extracted / prefix / "fallback/probe.c"),
                            str(extracted / component),
                        ]
                    )
                self.assertEqual(
                    packed.extractfile(
                        members[str(prefix / "fallback/probe.c")]
                    ).read(),
                    (repository / "fallback/probe.c").read_bytes(),
                )


if __name__ == "__main__":
    unittest.main()
