#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Espressif Systems (Shanghai) CO LTD
# SPDX-License-Identifier: Apache-2.0

"""Build one self-contained HTML report from per device type certification results.

Input: a directory of <device_type>.json, <device_type>.<test>.log and
<device_type>.device.log files written by
examples/all_device_types_app/pytest_all_device_types_emu.py.
Output: <output>/index.html, a dashboard built from
emu_cert_report_template.html with every log embedded (opened on click), and
<output>/summary.md.
"""

import argparse
import base64
import gzip
import json
import os
import pathlib
import re
from collections.abc import Iterator
from datetime import datetime, timezone

STATUS_LABELS = {
    "PASS": "Pass",
    "FAIL": "Fail",
    "ERROR": "Error",
    "CRASH": "Crash",
    "NOT_RUN": "Not run",
    "SKIP": "Skipped",
}
# Worst first. SKIP is left out: it does not count against the device type.
STATUS_SEVERITY = ["CRASH", "ERROR", "FAIL", "NOT_RUN", "PASS"]
DEVICE_ROW_ORDER = [*STATUS_SEVERITY, "SKIP"]

ENVIRONMENT_FILE = "environment.json"
TEMPLATE_FILE = pathlib.Path(__file__).with_name("emu_cert_report_template.html")
REPORT_DATA_PATTERN = re.compile(r"/\*REPORT\*/.*?/\*END\*/", re.DOTALL)
LOGS_PLACEHOLDER = "<!--LOGS-->"
ANSI_ESCAPE_PATTERN = re.compile(r"\x1b\[[0-9;?]*[A-Za-z]")


def get_device_status(result: dict) -> str:
    """The worst status among the tests of one device type."""
    statuses = {test["status"] for test in result["tests"]}
    for status in STATUS_SEVERITY:
        if status in statuses:
            return status
    return "SKIP" if statuses == {"SKIP"} else "ERROR"


def load_device_results(results_dir: pathlib.Path) -> list[dict]:
    """Results of every device type, the worst first."""
    results = [
        json.loads(path.read_text())
        for path in sorted(results_dir.glob("*.json"))
        if path.name != ENVIRONMENT_FILE
    ]
    results.sort(
        key=lambda result: (
            DEVICE_ROW_ORDER.index(get_device_status(result)),
            result["device_type"],
        )
    )
    return results


def iter_tests(results: list[dict]) -> Iterator[dict]:
    for result in results:
        yield from result["tests"]


def list_test_names(results: list[dict]) -> list[str]:
    """Names of the tests, in the order they were first run."""
    return list(dict.fromkeys(test["name"] for test in iter_tests(results)))


def sum_test_durations_s(tests) -> float:
    return sum(test["duration_s"] for test in tests)


def build_summary_sentence(results: list[dict]) -> str:
    if not results:
        return "No results were produced."
    devices_passed = sum(1 for r in results if get_device_status(r) == "PASS")
    runs = list(iter_tests(results))
    runs_passed = sum(1 for test in runs if test["status"] == "PASS")
    return (
        f"{devices_passed} of {len(results)} device types passed every test "
        f"({runs_passed} of {len(runs)} test runs passed)."
    )


class LogEmbedder:
    """Collects logs to embed, gzip compressed, and hands out element ids."""

    def __init__(self, results_dir: pathlib.Path) -> None:
        self.results_dir = results_dir
        self.script_elements: list[str] = []
        self.element_ids: dict[str, str] = {}

    def embed(self, filename: str) -> str:
        """Embed a log once, however many tests share it. Returns its id."""
        if filename in self.element_ids:
            return self.element_ids[filename]
        path = self.results_dir / filename if filename else None
        if not path or not path.is_file():
            return ""
        text = ANSI_ESCAPE_PATTERN.sub("", path.read_text(errors="replace"))
        data = base64.b64encode(gzip.compress(text.encode(), mtime=0)).decode()
        element_id = f"log-{len(self.script_elements)}"
        self.element_ids[filename] = element_id
        self.script_elements.append(
            f'<script type="application/octet-stream" id="{element_id}">{data}</script>'
        )
        return element_id


def build_run_details(meta: dict, results: list[dict]) -> list[dict]:
    """Rows of the build details panel; a row without a value is left out."""
    duration_s = sum_test_durations_s(iter_tests(results))
    rows = [
        {"k": "Branch", "v": meta["ref"], "code": True},
        {"k": "Commit", "v": meta["commit"], "code": True},
        {"k": "Pipeline", "v": meta["pipeline_id"], "href": meta["pipeline_url"]},
        {"k": "Application", "v": "all_device_types_app"},
        {"k": "Target", "v": meta["target"]},
        {"k": "Emulator", "v": meta["emulator"]},
        {"k": "ESP-IDF", "v": meta["idf"], "code": True},
        {"k": "connectedhomeip", "v": meta["chip"], "code": True},
        {"k": "Test time", "v": f"{duration_s / 60:.0f} min"},
    ]
    return [row for row in rows if row["v"]]


def build_test_entry(test: dict, logs: LogEmbedder) -> dict:
    return {
        "name": test["name"],
        "test_case": test.get("test_case", ""),
        "status": test["status"],
        "reason": test["reason"],
        "problems": test["problems"],
        "log": logs.embed(test["log"]),
    }


def build_device_entry(result: dict, logs: LogEmbedder) -> dict:
    tests = [build_test_entry(test, logs) for test in result["tests"]]
    return {
        "name": result["device_type"],
        "status": get_device_status(result),
        "setup_error": result.get("setup_error", ""),
        "duration_s": sum_test_durations_s(result["tests"]),
        "console": logs.embed(result.get("device_log", "")),
        "tests": tests,
    }


def build_report_data(results: list[dict], meta: dict, logs: LogEmbedder) -> dict:
    """The data the template renders."""
    devices = [build_device_entry(result, logs) for result in results]
    return {
        "header": "Matter certification tests",
        "title": "all_device_types_app on esp-emu",
        "meta": {
            "date": meta["generated"],
            "pipeline_url": meta["pipeline_url"],
            "pipeline_id": meta["pipeline_id"],
        },
        "build": build_run_details(meta, results),
        "tests": list_test_names(results),
        "devices": devices,
    }


def render_html(results: list[dict], meta: dict, results_dir: pathlib.Path) -> str:
    logs = LogEmbedder(results_dir)
    data = json.dumps(build_report_data(results, meta, logs))
    # Keep the data from ending the script element it is embedded in.
    data = data.replace("</", "<\\/")
    page = REPORT_DATA_PATTERN.sub(lambda _: data, TEMPLATE_FILE.read_text(), count=1)
    return page.replace(LOGS_PLACEHOLDER, "\n".join(logs.script_elements), 1)


def render_markdown(results: list[dict]) -> str:
    names = list_test_names(results)
    lines = [
        build_summary_sentence(results),
        "",
        "| Device type | " + " | ".join(names) + " |",
        "|---|" + "---|" * len(names),
    ]
    for result in results:
        labels = {t["name"]: STATUS_LABELS[t["status"]] for t in result["tests"]}
        cells = " | ".join(labels.get(name, "-") for name in names)
        lines.append(f"| {result['device_type']} | {cells} |")
    return "\n".join(lines) + "\n"


def load_run_metadata(results_dir: pathlib.Path) -> dict:
    """Describe the run: the pipeline it is from and what was tested."""
    environment_path = results_dir / ENVIRONMENT_FILE
    environment = (
        json.loads(environment_path.read_text()) if environment_path.is_file() else {}
    )
    return {
        "generated": datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC"),
        "commit": os.environ.get("CI_COMMIT_SHORT_SHA", ""),
        "ref": os.environ.get("CI_COMMIT_REF_NAME", ""),
        "pipeline_url": os.environ.get("CI_PIPELINE_URL", ""),
        "pipeline_id": os.environ.get("CI_PIPELINE_ID", ""),
        "idf": os.environ.get("IDF_CHECKOUT_REF", ""),
        "chip": os.environ.get("CHIP_SHORT_HASH", ""),
        "target": environment.get("target", ""),
        "emulator": environment.get("emulator", ""),
    }


def parse_arguments() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("results_dir", type=pathlib.Path)
    parser.add_argument("--output", type=pathlib.Path, default=pathlib.Path("report"))
    return parser.parse_args()


def main() -> None:
    args = parse_arguments()
    results = load_device_results(args.results_dir)
    meta = load_run_metadata(args.results_dir)

    args.output.mkdir(parents=True, exist_ok=True)
    html_path = args.output / "index.html"
    html_path.write_text(render_html(results, meta, args.results_dir))
    (args.output / "summary.md").write_text(render_markdown(results))

    print(build_summary_sentence(results))
    print(f"Report written to {html_path}")


if __name__ == "__main__":
    main()
