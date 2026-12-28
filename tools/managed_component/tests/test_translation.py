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

"""GN scope/list normalization and deterministic CMake rendering contracts."""

import multiprocessing
import os
from pathlib import Path
import shutil
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from utils.cmake import quote, render_template
from code_generation.generate import generate
from code_generation.include_tree import export_include
from code_generation.gn_compiler import find_target, gn_json
from code_generation.sources import SourceCompiler, source_body
from utils.execution import CodegenError, run
from validation.headers import consume_script, native_inputs, native_profiles


FIXTURES = Path(__file__).resolve().parent / "fixtures/translation"


class TranslationTest(unittest.TestCase):
    def test_native_profiles_explain_environment_failures_and_allow_activation(self):
        with tempfile.TemporaryDirectory() as temporary:
            work = Path(temporary)
            root = work / "source"
            shutil.copytree(FIXTURES, root)
            build_file = root / "BUILD.gn"
            build_file.write_text(
                'import(getenv("_PW_ACTUAL_ENVIRONMENT_ROOT") + "/environment.gni")\n'
                + build_file.read_text()
            )
            environment = work / "publisher-environment"
            matrix = {"native_arguments": "", "cases": {}}
            with patch.dict(
                os.environ, {"_PW_ACTUAL_ENVIRONMENT_ROOT": str(environment)}
            ):
                with self.assertRaises(CodegenError) as failure:
                    native_profiles(root, work, matrix, shutil.which("gn"))
                self.assertIn("Activate", str(failure.exception))
                self.assertIn("_PW_ACTUAL_ENVIRONMENT_ROOT", str(failure.exception))
                environment.mkdir()
                (environment / "environment.gni").write_text("")
                builds = native_profiles(root, work, matrix, shutil.which("gn"))
                self.assertTrue((builds["defaults"] / "build.ninja").is_file())

    def test_unavailable_validation_options_fail_instead_of_reducing_coverage(self):
        with tempfile.TemporaryDirectory() as temporary:
            work = Path(temporary)
            root = work / "source"
            shutil.copytree(FIXTURES, root)
            with self.assertRaises(CodegenError) as failure:
                native_profiles(
                    root,
                    work,
                    {
                        "native_arguments": "",
                        "cases": {"unsupported": "unknown_sdk_option=true"},
                    },
                    shutil.which("gn"),
                )
            self.assertIn("unknown_sdk_option", str(failure.exception))

    def test_native_scope_list_and_cross_process_determinism(self):
        gn, cmake = shutil.which("gn"), shutil.which("cmake")
        self.assertTrue(gn and cmake, "Activate publisher tools before contract tests")
        with tempfile.TemporaryDirectory() as temporary:
            work = Path(temporary)
            root = work / "source"
            shutil.copytree(FIXTURES, root)
            artifact = work / "generated"
            builds = {}
            for feature, threshold in (
                ("true", "9223372036854775807"),
                ("false", "-9223372036854775808"),
                ("false", "0"),
            ):
                build = work / "native" / threshold
                run(
                    [
                        gn,
                        "gen",
                        str(build),
                        f"--root={root}",
                        f"--args=feature={feature} threshold={threshold}"
                        + (
                            ' fixture_profile="publisher"' if feature == "false" else ""
                        ),
                    ]
                )
                builds[feature] = build
                if feature == "true":
                    manifest = generate(root, build, ["//:probe"], artifact, gn)
                else:
                    regenerated = work / f"same-profile-{threshold}"
                    generate(
                        root,
                        build,
                        ["//:probe"],
                        regenerated,
                        gn,
                        profile_build=builds["true"],
                    )
                    self.assertEqual(
                        (regenerated / "chip_config.cmake").read_bytes(),
                        (artifact / "chip_config.cmake").read_bytes(),
                    )
                values = {
                    name: value
                    for name, value in native_inputs(gn, build).items()
                    if name != "block_default"
                }
                destination = work / "consumed" / threshold
                self.consume(cmake, destination, artifact, manifest, values)
                native = next(
                    iter(
                        gn_json(
                            gn, root, "desc", str(build), "//:probe", "--format=json"
                        ).values()
                    )
                )
                self.assertEqual(
                    (destination / "defines.txt").read_text().splitlines(),
                    native["defines"],
                )
            # Native GN permits an empty string element; this backend rejects it
            # because CMake lists cannot distinguish it reliably from no element.
            run(
                [
                    gn,
                    "gen",
                    str(work / "native-empty-item"),
                    f"--root={root}",
                    '--args=caption="empty" feature=false',
                ]
            )
            self.consume(
                cmake,
                work / "empty-item",
                artifact,
                manifest,
                {"caption": "empty", "feature": "false"},
                "Empty string list elements are unsupported",
            )
            for seed in (1, 2):
                regenerated = work / f"hash-seed-{seed}"
                with patch.dict(os.environ, PYTHONHASHSEED=str(seed)):
                    with multiprocessing.get_context("spawn").Pool(1) as worker:
                        worker.apply_async(
                            generate,
                            (root, builds["true"], ["//:probe"], regenerated, gn),
                        ).get(timeout=120)
                self.assertEqual(
                    (regenerated / "chip_config.cmake").read_bytes(),
                    (artifact / "chip_config.cmake").read_bytes(),
                )
            values = native_inputs(gn, builds["true"])
            for index, (override, native_args) in enumerate(
                (
                    ({"reassign": "true"}, "reassign=true"),
                    (
                        {"reassign": "true", "feature": "false"},
                        "reassign=true feature=false",
                    ),
                    ({"caption": "bad"}, 'caption="bad"'),
                    ({"feature": "wrong"}, 'feature="wrong"'),
                    (
                        {"caption": "missing", "feature": "false"},
                        'caption="missing" feature=false',
                    ),
                )
            ):
                name = str(index)
                self.consume(
                    cmake,
                    work / f"rejected-{name}",
                    artifact,
                    manifest,
                    {**values, **override},
                    "",
                )
                with self.assertRaises(CodegenError):
                    run(
                        [
                            gn,
                            "gen",
                            str(work / "native" / f"invalid-{name}"),
                            f"--root={root}",
                            f"--args={native_args}",
                        ]
                    )

    def test_header_actions_from_different_directories_produce_their_headers(self):
        gn, cmake = shutil.which("gn"), shutil.which("cmake")
        self.assertTrue(gn and cmake, "Activate publisher tools before contract tests")
        with tempfile.TemporaryDirectory() as temporary:
            work = Path(temporary)
            root = work / "source"
            shutil.copytree(FIXTURES, root)
            labels = ["//first:header", "//second:header"]
            for directory in ("first", "second"):
                source = root / directory
                source.mkdir()
                (source / "generate.py").write_text(
                    "from pathlib import Path\nimport sys\n"
                    f"Path(sys.argv[1]).write_text('#define {directory.upper()} 1\\n')\n"
                )
                (source / "BUILD.gn").write_text(
                    'action("header") {\n'
                    '  script = "generate.py"\n'
                    f'  outputs = [ "$root_gen_dir/include/{directory}.h" ]\n'
                    f'  args = [ rebase_path("$root_gen_dir/include/{directory}.h", root_build_dir) ]\n'
                    "}\n"
                )
            build_file = root / "BUILD.gn"
            build_file.write_text(
                build_file.read_text()
                + '\ngroup("headers") { deps = [ "//first:header", "//second:header" ] }\n'
            )
            run(["git", "init", "-q"], cwd=root)
            run(["git", "add", "first", "second"], cwd=root)
            build = work / "native"
            run([gn, "gen", str(build), f"--root={root}"])
            generated = work / "generated"
            generate(root, build, labels, generated / "gn", gn)
            artifact = work / "published"
            export_include(generated, artifact)
            shutil.rmtree(root)
            consumer = work / "consume.cmake"
            consumer.write_text(
                f"set(PYTHON {quote(sys.executable)})\n"
                f"include({quote(str(artifact / 'chip_config.cmake'))})\n"
                "managed_component_resolve_args()\n"
                f"include({quote(str(artifact / 'headers.cmake'))})\n"
            )
            destination = work / "consumer"
            destination.mkdir()
            consume_script(cmake, consumer, destination)
            for directory in ("first", "second"):
                self.assertEqual(
                    (destination / f"gen/include/{directory}.h").read_text(),
                    f"#define {directory.upper()} 1\n",
                )

    def test_source_selection_matches_native_file_scope_and_conditional_targets(self):
        gn, cmake = shutil.which("gn"), shutil.which("cmake")
        self.assertTrue(gn and cmake, "Activate publisher tools before contract tests")
        with tempfile.TemporaryDirectory() as temporary:
            work = Path(temporary)
            root = work / "source"
            shutil.copytree(FIXTURES, root)
            for index, (feature, caption) in enumerate(
                (("true", "base"), ("false", "base"), ("false", "custom"))
            ):
                build = work / f"native-{index}"
                run(
                    [
                        gn,
                        "gen",
                        str(build),
                        f"--root={root}",
                        f'--args=feature={feature} caption="{caption}"',
                    ]
                )
                tree = gn_json(
                    gn, root, "format", "--dump-tree=json", str(root / "BUILD.gn")
                )
                arguments = {
                    item["name"]: item
                    for item in gn_json(
                        gn, root, "args", str(build), "--list", "--json"
                    )
                }
                functions, variants = [], []
                for number, (target, guards) in enumerate(find_target(tree, "backend")):
                    prelude, body = source_body(tree, target, guards)
                    compiler = SourceCompiler(
                        "//:backend", "//BUILD.gn", body, guards, arguments
                    )
                    compiler.prelude = prelude
                    lines = compiler.compile()
                    name = f"backend_{number}"
                    functions.append(
                        {
                            "label": "//:backend",
                            "name": name,
                            "lines": lines,
                        }
                    )
                    variants.append({"name": name, "kind": "source_set"})
                functions.append(
                    {
                        "label": "//:backend",
                        "name": "backend",
                        "wrapper": render_template(
                            "variants.cmake.jinja",
                            {
                                "name": "backend",
                                "label": "//:backend",
                                "variants": variants,
                                "outputs": ["sources"],
                            },
                        ),
                    }
                )
                program = render_template(
                    "chip_config.cmake.jinja",
                    {
                        "functions": functions,
                        "profile": {"chip_device_platform": "esp32"},
                        "domains": {},
                        "resolver_lines": [],
                        "writer": False,
                    },
                )
                component = work / f"component-{index}.cmake"
                component.write_text(program)
                script = work / f"consume-{index}.cmake"
                result = work / f"sources-{index}.txt"
                script.write_text(
                    "cmake_minimum_required(VERSION 3.20)\n"
                    f"include({quote(str(component))})\n"
                    f"set(MC_GN_feature {feature})\n"
                    f"set(MC_GN_caption {quote(caption)})\n"
                    "backend(selected)\n"
                    f'file(WRITE {quote(str(result))} "${{selected_sources}}")\n'
                )
                run([cmake, "-DMC_GN_chip_device_platform=esp32", "-P", str(script)])
                native = next(
                    iter(
                        gn_json(
                            gn, root, "desc", str(build), "//:backend", "--format=json"
                        ).values()
                    )
                )
                self.assertEqual(
                    result.read_text().split(";"),
                    [path[2:] for path in native["sources"]],
                )
                with self.assertRaises(CodegenError):
                    run(
                        [cmake, "-DMC_GN_chip_device_platform=linux", "-P", str(script)]
                    )

    def consume(self, cmake, destination, artifact, manifest, values, failure=None):
        destination.mkdir(parents=True)
        script = destination / "consume.cmake"
        arguments = "\n".join(
            f"set(MC_GN_{key} {quote(value)})" for key, value in sorted(values.items())
        )
        script.write_text(
            f"include({quote(str(artifact / 'chip_config.cmake'))})\n"
            f"{arguments}\n"
            "managed_component_resolve_args()\n"
            f"{manifest['targets'][0]['function']}(probe)\n"
            'string(REPLACE ";" "\\n" definitions "${probe_defines}")\n'
            'file(WRITE "defines.txt" "${definitions}")\n'
        )
        consume_script(cmake, script, destination, expect_failure=failure)


if __name__ == "__main__":
    unittest.main()
