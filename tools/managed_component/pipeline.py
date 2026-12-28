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

"""Generate a local candidate, validate it, and record evidence without uploading."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

import yaml

from utils.execution import CodegenError, run
from publication.package import stage_package
from publication.payload import load_payload_policy
from utils.paths import INPUTS_RELATIVE_PATH, REPOSITORY
from utils.inputs import checkout_inputs, input_digest, verify_checkout_inputs
from validation.applications import (
    build_application,
    check_upstream_arguments,
    prepare_application,
)
from validation.compare import compare_applications, compare_sizes, compiler_nm
from validation.headers import native_profiles, validate


def save_report(work, report):
    temporary = work / "report.json.tmp"
    temporary.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    temporary.replace(work / "report.json")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repository", type=Path, default=REPOSITORY)
    parser.add_argument(
        "--work-dir",
        type=Path,
        required=True,
        help="New or empty workspace; prefer disk over tmpfs",
    )
    parser.add_argument(
        "--matrix",
        type=Path,
        help="Override the selected checkout’s inputs/validation.yml",
    )
    parser.add_argument(
        "--case",
        action="append",
        help="Application case from the matrix; repeat to select several",
    )
    parser.add_argument(
        "--headers-only",
        action="store_true",
        help="Validate/export headers only; does not certify a package",
    )
    parser.add_argument(
        "--skip-builds",
        action="store_true",
        help="Generate/pack locally; result is not release-validated",
    )
    parser.add_argument(
        "--keep-builds",
        action="store_true",
        help="Keep successful application build trees for diagnosis",
    )
    parser.add_argument(
        "--jobs",
        type=int,
        default=os.cpu_count() or 1,
        help="Parallel build jobs (default: logical CPU count)",
    )
    args = parser.parse_args()
    if args.jobs < 1:
        parser.error("--jobs must be positive")
    repository, work = args.repository.resolve(), args.work_dir.resolve()
    if work.exists() and (not work.is_dir() or any(work.iterdir())):
        parser.error(f"Use a new or empty workspace: {work}")
    work.mkdir(parents=True, exist_ok=True)
    report = {
        "status": "running",
        "remote_upload": False,
        "jobs": args.jobs,
        "repository": str(repository),
        "applications": {},
    }
    save_report(work, report)
    stage = "preflight"
    try:
        inputs_directory = repository / INPUTS_RELATIVE_PATH
        matrix_path = (args.matrix or inputs_directory / "validation.yml").resolve()
        matrix_text = matrix_path.read_text()
        matrix = yaml.safe_load(matrix_text)
        if (
            not isinstance(matrix, dict)
            or not isinstance(matrix.get("cases"), dict)
            or not matrix["cases"]
            or not isinstance(matrix.get("applications"), dict)
            or not matrix["applications"]
            or not isinstance(matrix.get("native_arguments"), str)
        ):
            raise CodegenError("Matrix must declare header cases and application cases")
        for name in (*matrix["cases"], *matrix["applications"]):
            if not isinstance(name, str) or not re.fullmatch(
                r"[A-Za-z0-9][A-Za-z0-9_.-]*", name
            ):
                raise CodegenError(f"Invalid workspace case name: {name!r}")
        for config in matrix["applications"].values():
            if not isinstance(config, dict):
                raise CodegenError("Application case must be a mapping")
            example = config.get("example", "")
            if example and (
                not isinstance(example, str)
                or not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]*", example)
            ):
                raise CodegenError(f"Invalid example directory: {example!r}")
        cases = list(dict.fromkeys(args.case or matrix["applications"]))
        unknown = set(cases) - set(matrix["applications"])
        if unknown:
            raise CodegenError(f"Unknown application cases: {sorted(unknown)}")
        required_inputs = ["sources.yml"]
        if not args.headers_only:
            required_inputs.extend(
                ("payload.yml", "component_sources.cmake", "idf_component_base.yml")
            )
        for name in required_inputs:
            if not (inputs_directory / name).is_file():
                raise CodegenError(f"Missing checkout input: {inputs_directory / name}")
        tools = {name: shutil.which(name) for name in ("gn", "ninja", "cmake")}
        if not all(tools.values()):
            raise CodegenError(
                f"Missing publisher tools: {[name for name, path in tools.items() if not path]}"
            )
        if (
            not args.headers_only
            and not args.skip_builds
            and not os.environ.get("IDF_PATH")
        ):
            raise CodegenError(
                "Activate the matching ESP-IDF environment before application validation"
            )
        if not args.headers_only and not shutil.which("compote"):
            raise CodegenError(
                "Component Manager compote is required for local packaging"
            )
        inputs = {
            path: checkout_inputs(path, exclude=(work,))
            for path in {repository, REPOSITORY}
        }
        if matrix_path.read_text() != matrix_text:
            raise CodegenError("Validation matrix changed during preflight")
        root = repository / "connectedhomeip/connectedhomeip/config/esp32"
        report["esp_matter_commit"] = run(
            ["git", "rev-parse", "HEAD"], cwd=repository
        ).strip()
        report["chip_commit"] = run(["git", "rev-parse", "HEAD"], cwd=root).strip()
        if idf_path := os.environ.get("IDF_PATH"):
            report["idf_path"] = str(Path(idf_path).resolve())
            report["idf_commit"] = run(
                ["git", "rev-parse", "HEAD"], cwd=idf_path
            ).strip()
            report["idf_version"] = run(
                [sys.executable, str(Path(idf_path) / "tools/idf.py"), "--version"]
            ).strip()
        report["checkout_changes"] = run(
            ["git", "status", "--porcelain"], cwd=repository
        ).splitlines()
        report["input_fingerprints"] = {
            str(path): input_digest(value) for path, value in inputs.items()
        }
        report["matrix_sha256"] = hashlib.sha256(matrix_text.encode()).hexdigest()
        report["requested_applications"] = cases

        def verify_inputs():
            for path, fingerprint in inputs.items():
                verify_checkout_inputs(path, fingerprint, exclude=(work,))

        stage = "native header profiles"
        builds = native_profiles(root, work, matrix, tools["gn"])
        stage = "header generation and differential validation"
        report["headers"] = validate(
            root,
            work / "headers",
            builds,
            source_policy=inputs_directory / "sources.yml",
            sdk_includes=None
            if args.headers_only
            else set(load_payload_policy(repository)["include_directories"]),
            **tools,
        )
        verify_inputs()
        save_report(work, report)
        if args.headers_only:
            report["status"] = "headers-validated"
            return
        stage = "local packaging"
        package, report["candidate"] = stage_package(
            Path(report["headers"]["publisher_manifest"]).parents[1],
            work,
            repository=repository,
        )
        verify_inputs()
        save_report(work, report)
        if args.skip_builds:
            report["status"] = "generated-not-build-validated"
            return
        for name in cases:
            config = matrix["applications"][name]
            entry = report["applications"][name] = {}
            projects = {}
            for mode, description in (
                ("native", "Native SDK"),
                ("managed", "Local override"),
            ):
                stage = f"{name}: {description} build"
                native_build = mode == "native"
                project, esp_matter_root = prepare_application(
                    name,
                    config,
                    package,
                    work,
                    repository=repository,
                    native=native_build,
                )
                projects[mode] = project
                result = entry[mode] = build_application(
                    name,
                    config,
                    project,
                    package,
                    args.jobs,
                    native=native_build,
                    esp_matter_path=esp_matter_root,
                    repository=repository,
                )
                save_report(work, report)
                if not result["passed"]:
                    raise CodegenError(
                        f"{description} build failed; see {result['log']}"
                    )
            verify_inputs()
            native, managed = projects["native"], projects["managed"]
            stage = f"{name}: application size comparison"
            entry["size_bytes"] = compare_sizes(native, managed)
            stage = f"{name}: upstream CHIP argument comparison"
            check_upstream_arguments(native, managed, repository, package)
            entry["upstream_arguments_identical"] = True
            stage = f"{name}: SDK comparison"
            entry["comparison"] = compare_applications(
                native, managed, report["headers"]["headers"], compiler_nm(native)
            )
            save_report(work, report)
            if not entry["comparison"]["passed"]:
                raise CodegenError(
                    f"SDK/component output differences for {name}; inspect report.json"
                )
            if not args.keep_builds:
                for project in (native, managed):
                    shutil.rmtree(project / "build")
            save_report(work, report)
        report["status"] = "validated"
    except KeyboardInterrupt:
        report.update(status="failed", failed_stage=stage, error="Interrupted")
        parser.exit(130, f"Interrupted; report: {work / 'report.json'}\n")
    except (
        CodegenError,
        OSError,
        ValueError,
        yaml.YAMLError,
        subprocess.TimeoutExpired,
    ) as error:
        report.update(status="failed", failed_stage=stage, error=str(error))
        parser.exit(1, f"{stage}: {error}\nReport: {work / 'report.json'}\n")
    except Exception as error:
        report.update(
            status="failed",
            failed_stage=stage,
            error=f"{type(error).__name__}: {error}",
        )
        raise
    finally:
        save_report(work, report)
        print(f"{report['status']}: {work / 'report.json'}", flush=True)


if __name__ == "__main__":
    main()
