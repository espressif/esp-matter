# SPDX-FileCopyrightText: 2026 Espressif Systems (Shanghai) CO LTD
# SPDX-License-Identifier: Apache-2.0

"""Python certification tests for all_device_types_app under esp-emu.

Each device type runs on a fresh emulator instance. Each test has a setup and
a cleanup: the setup creates the device type on a device in its factory state,
the test commissions the device, and the cleanup erases the stored data and
resets the device. Thus a test cannot change the result of the next one.
Emulators that run on one host see the mDNS records of each other. With
EMU_CERT_DISCRIMINATOR the device gets a discriminator of its own, and thus the
controller does not find the device of another run. The controller compares
only the upper 4 bits, so these must differ between the runs.
The tests are listed in tools/ci/emu_certification_tests.json. The results and logs are written to
EMU_CERT_RESULTS_DIR for tools/ci/emu_cert_report.py.
"""

import dataclasses
import itertools
import json
import os
import pathlib
import re
import shlex
import shutil
import subprocess
import sys
import time
from typing import NamedTuple

import pexpect
import pytest
from pytest_embedded import Dut

ESP_MATTER_PATH = pathlib.Path(__file__).resolve().parents[2]
PYTHON_TESTING_PATH = (
    ESP_MATTER_PATH / "connectedhomeip" / "connectedhomeip" / "src" / "python_testing"
)
RESULTS_DIR = pathlib.Path(
    os.environ.get("EMU_CERT_RESULTS_DIR", ESP_MATTER_PATH / "emu_cert_results")
)
TESTS_JSON = pathlib.Path(
    os.environ.get(
        "EMU_CERT_TESTS_JSON",
        ESP_MATTER_PATH / "tools" / "ci" / "emu_certification_tests.json",
    )
)
TEST_DEFINITIONS_JSON = (
    ESP_MATTER_PATH / "tools" / "ci" / "certification_test_commands.json"
)
MATTER_TEST_PYTHON = os.environ.get("MATTER_TEST_PYTHON", sys.executable)
DEFAULT_DEVICE_TYPES = "on_off_light,dimmable_light"

PASS, FAIL, ERROR, SKIP = "PASS", "FAIL", "ERROR", "SKIP"
CRASH, NOT_RUN = "CRASH", "NOT_RUN"
NOT_FAILED = (PASS, SKIP)

TEST_TIMEOUT_S = 600
CONSOLE_LOG_SETTLE_S = 1

# The device answers busy while it is in a CASE handshake that the controller
# gave up on. A script that saw this is run again, on a clean device.
BUSY_PATTERN = re.compile(r"Received busy status report with minimum wait time: \d+ ms")
CASE_TIMEOUT_PATTERN = re.compile(r"CASESession timed out while waiting for a response")
BUSY_RETRIES = 2
NVS_PARTITION = "nvs"

# The discriminator of the build. EMU_CERT_DISCRIMINATOR gives the device
# another one. The device keeps it in the "fctry" partition (see
# sdkconfig.defaults.emu), which the cleanup does not erase.
DEFAULT_DISCRIMINATOR = 3840
MAX_DISCRIMINATOR = 0xFFF
DISCRIMINATOR = int(os.environ.get("EMU_CERT_DISCRIMINATOR", DEFAULT_DISCRIMINATOR))
SHELL_PROMPT_RETRIES = 5

TIMEOUT_ARG_PATTERN = re.compile(r"--timeout\s+(\d+)")
SUMMARY_PATTERN = re.compile(
    r"Test results:\s*"
    r"Error\s+(?P<error>\d+),\s*"
    r"Executed\s+(?P<executed>\d+),\s*"
    r"Failed\s+(?P<failed>\d+),\s*"
    r"Passed\s+(?P<passed>\d+),\s*"
    r"Requested\s+(?P<requested>\d+),\s*"
    r"Skipped\s+(?P<skipped>\d+)"
)
RESULT_PATTERN = r"\[Test\] {test_case} (PASS|FAIL|ERROR|SKIP)\b"
FAILURE_PATTERN = re.compile(r"TestFailure: Details=(.*), Extras=")
COMMISSIONING_FAILURE_PATTERN = re.compile(r"Failed to commission: (.*)")
CRASH_PATTERN = re.compile(
    r"abort\(\) was called.*|Guru Meditation Error.*|assert failed.*"
    r"|Stack smashing protect failure.*|\*\*\*ERROR\*\*\* A stack overflow.*"
    r"|Task watchdog got triggered.*"
)
PROBLEM_BLOCK_PATTERN = re.compile(
    r"Problem: (?P<severity>\w+)[ \t]*\n"
    r"\s*test_name: (?P<test_name>[^\n]*)\n"
    r"\s*location:(?P<location>(?:(?!\n\s*problem:).)*)\n"
    r"\s*problem: (?P<problem>[^\n]*)\n"
    r"\s*spec_location: (?P<spec_location>[^\n]*)",
    re.DOTALL,
)
CREATE_REJECTED_MESSAGE = "Command returned non-zero error code"
CREATE_ERROR_PATTERN = re.compile(r"E \(\d+\) esp_matter_console_helpers: (.*)")
# The app logs this only for a device type that the build cannot have.
CREATE_UNSUPPORTED_MESSAGE = "Device type not supported in this build"


@dataclasses.dataclass
class ScriptRun:
    """One invocation of a test script.

    `tests` maps a test name to its test case in the script, or to "" when the
    whole script is the test.
    """

    script: str
    args: str
    tests: dict[str, str] = dataclasses.field(default_factory=dict)
    timeout: int = 0

    @property
    def test_cases(self) -> list[str]:
        return [test_case for test_case in self.tests.values() if test_case]


class SetupError(NamedTuple):
    """Why the device could not be set up for a script, or cleaned up after it."""

    reason: str
    crashed: bool = False
    unsupported: bool = False


class ScriptOutcome(NamedTuple):
    """What one script did on a clean device.

    `log` has every attempt. `output` is the last attempt, the one to judge,
    or None when the script did not run. `stop` is why the device cannot be
    used for the next script.
    """

    log: str = ""
    output: str | None = None
    timed_out: bool = False
    crash: str = ""
    stop: SetupError | None = None


def list_all_device_types() -> list[str]:
    header = pathlib.Path(__file__).parent / "main" / "device_types.h"
    return re.findall(r'\{"(\w+)",\s*ESP_MATTER_', header.read_text())


def get_selected_device_types() -> list[str]:
    """EMU_DEVICE_TYPES: "all", or comma separated names as accepted by `create`.

    In a GitLab job with `parallel:` each job takes every CI_NODE_TOTAL-th
    device type, so the jobs share the list evenly.
    """
    value = os.environ.get("EMU_DEVICE_TYPES", DEFAULT_DEVICE_TYPES)
    if value.strip() == "all":
        names = list_all_device_types()
    else:
        names = [name.strip() for name in value.split(",") if name.strip()]
    index = int(os.environ.get("CI_NODE_INDEX", "1"))
    total = int(os.environ.get("CI_NODE_TOTAL", "1"))
    return names[index - 1 :: total]


def load_script_runs() -> tuple[str, list[ScriptRun]]:
    """Return the commissioning arguments and the script invocations to make.

    Each test has its own invocation, and thus its own setup and cleanup.
    """
    selection = json.loads(TESTS_JSON.read_text())
    definitions = json.loads(TEST_DEFINITIONS_JSON.read_text())["test_cases"]
    branch = os.environ.get("CI_COMMIT_REF_NAME", "")

    runs: list[ScriptRun] = []
    for entry in selection["test_cases"]:
        if isinstance(entry, str):
            name, config = entry, definitions[entry]
        else:
            name, config = entry["name"], entry
        if config.get("skip") or (branch and branch == config.get("skip_on_branch")):
            continue
        script = config["script"]
        test_case = config.get("test_case", "")
        args = config.get("args", "")
        timeouts = [int(t) for t in TIMEOUT_ARG_PATTERN.findall(args)]
        args = " ".join(TIMEOUT_ARG_PATTERN.sub("", args).split())

        runs.append(ScriptRun(script, args, {name: test_case}, max([0, *timeouts])))
    return selection["commissioning_args"], runs


def build_test_result(name: str, status: str, reason: str, **fields) -> dict:
    """Result of one test, as written to the JSON of its device type."""
    return {
        "name": name,
        "test_case": "",
        "status": status,
        "reason": reason,
        "duration_s": 0.0,
        "counts": {},
        "problems": [],
        "log": "",
        **fields,
    }


def build_not_run_result(name: str, reason: str) -> dict:
    return build_test_result(name, NOT_RUN, reason)


def parse_reported_problems(output: str) -> list[dict]:
    problems = []
    for match in PROBLEM_BLOCK_PATTERN.finditer(output):
        problem = match.groupdict()
        problem["location"] = " ".join(problem["location"].split())
        problems.append(problem)
    return problems


def determine_test_status(output: str, test_case: str, counts: dict) -> tuple[str, str]:
    """Status and reason of one test of a script that ran to its summary."""
    if not test_case:
        failure = FAILURE_PATTERN.search(output)
        reason = failure.group(1) if failure else ""
        if counts["error"]:
            return ERROR, reason or "test errored"
        if counts["failed"]:
            return FAIL, reason
        if not counts["passed"]:
            return SKIP, "the test skipped itself"
        return PASS, ""

    result = re.search(RESULT_PATTERN.format(test_case=re.escape(test_case)), output)
    if not result:
        return ERROR, "the test did not report a result"
    status = result.group(1)
    if status == SKIP:
        return status, "the test skipped itself"
    if status == PASS:
        return status, ""
    start = output.rfind(f"[Test] {test_case}", 0, result.start())
    failure = FAILURE_PATTERN.search(output, max(start, 0), result.end())
    return status, failure.group(1) if failure else ""


def all_tests_passed(output: str) -> bool:
    """Whether the script ran its tests and none of them failed or errored."""
    match = SUMMARY_PATTERN.search(output)
    return bool(match) and int(match["error"]) == 0 and int(match["failed"]) == 0


def device_was_busy(output: str) -> bool:
    """Whether the device refused a CASE handshake of the script."""
    return bool(BUSY_PATTERN.search(output) or CASE_TIMEOUT_PATTERN.search(output))


def build_script_command(run: ScriptRun, extra_args: str) -> list[str]:
    command = [MATTER_TEST_PYTHON, run.script, *shlex.split(extra_args)]
    if run.test_cases:
        command += ["--tests", *run.test_cases]
    command += shlex.split(run.args)
    if run.timeout:
        command += ["--timeout", str(run.timeout)]
    return command


def run_script_once(command: list[str]) -> tuple[str, bool]:
    """Run the script once. Returns its output and whether it timed out."""
    try:
        completed = subprocess.run(
            command,
            cwd=PYTHON_TESTING_PATH,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            timeout=TEST_TIMEOUT_S,
        )
    except subprocess.TimeoutExpired as e:
        output = e.stdout if isinstance(e.stdout, str) else (e.stdout or b"").decode()
        return output, True
    return completed.stdout, False


def get_run_failure_reason(timed_out: bool, counts: dict, commissioning_failure) -> str:
    """Why no test of a run can be judged, "" when they can."""
    if timed_out:
        return f"timed out after {TEST_TIMEOUT_S}s"
    if not counts:
        return "no test summary (the test did not start)"
    if commissioning_failure:
        return f"commissioning failed: {commissioning_failure.group(1)}"
    return ""


def filter_problems_for_test(
    problems: list[dict], test_case: str, status: str, run: ScriptRun
) -> list[dict]:
    """Problems of one test. Those that name no test of the run go to the
    tests that did not pass."""
    return [
        p
        for p in problems
        if p["test_name"] == test_case
        or (p["test_name"] not in run.test_cases and status != PASS)
    ]


def read_console_log(dut: Dut, settle: bool = False) -> str:
    if settle:
        time.sleep(CONSOLE_LOG_SETTLE_S)
    return pathlib.Path(dut.logfile).read_text(errors="replace")


def find_crash_in_console_log(dut: Dut, offset: int) -> str:
    """Return the crash line logged by the device after `offset`, if any."""
    match = CRASH_PATTERN.search(read_console_log(dut, settle=True), offset)
    return match.group(0).strip() if match else ""


def write_environment_info(dut: Dut) -> None:
    path = RESULTS_DIR / "environment.json"
    if path.exists():
        return
    try:
        version = subprocess.run(
            ["esp-emu", "--version"], capture_output=True, text=True, timeout=30
        ).stdout
        emulator = (re.findall(r"esp-emu \S+", version) or ["esp-emu"])[-1]
    except (OSError, subprocess.TimeoutExpired):
        emulator = "esp-emu"
    path.write_text(json.dumps({"target": dut.target, "emulator": emulator}))


def mark_interrupted_tests_crashed(run_results: list[dict], crash: str) -> None:
    """Report the crash on the tests it interrupted.

    Tests that had already passed finished before the crash.
    """
    interrupted = [r for r in run_results if r["status"] != PASS] or run_results
    for result in interrupted:
        result["status"] = CRASH
        result["reason"] = f"device crashed: {crash}"


def get_create_error(console_log: str) -> SetupError:
    """Why the device rejected `create`, with the errors that it logged.

    Only a device type that the app reports as not supported is unsupported.
    Each other error is a failure of the device.
    """
    errors = [error.strip() for error in CREATE_ERROR_PATTERN.findall(console_log)]
    for error in errors:
        if CREATE_UNSUPPORTED_MESSAGE in error:
            return SetupError(error, unsupported=True)
    detail = "; ".join(errors) or "the device logged no error"
    return SetupError(f"create failed: {detail}")


def set_up_device(dut: Dut, device_type: str, log_offset: int) -> SetupError | None:
    """Create the device type on a device that is in its factory state.

    The create prompt shows that the device has no stored device type. The
    commissioning window shows that it has no fabric.
    """
    try:
        dut.expect("Enter command: create", timeout=60)
        # The console drops input typed before its prompt is up.
        dut.expect_exact(f"{dut.target}>", timeout=30)
        dut.write(f"create {device_type}")
        match = dut.expect(
            ["Commissioning window opened", CREATE_REJECTED_MESSAGE], timeout=60
        )
    except pexpect.TIMEOUT:
        crash = find_crash_in_console_log(dut, log_offset)
        if crash:
            return SetupError(
                f"device crashed before commissioning: {crash}", crashed=True
            )
        return SetupError("device did not open its commissioning window")
    if CREATE_REJECTED_MESSAGE.encode() in match.group(0):
        return get_create_error(read_console_log(dut, settle=True)[log_offset:])
    return None


def set_device_discriminator(dut: Dut, log_offset: int) -> SetupError | None:
    """Store DISCRIMINATOR on the device. A reset puts it into effect."""
    command = f"matter config discriminator {DISCRIMINATOR}"
    # The shell drops input typed before it is up.
    for _ in range(SHELL_PROMPT_RETRIES):
        dut.write(command)
        try:
            dut.expect_exact(f"Setup discriminator set to: {DISCRIMINATOR}", timeout=5)
            return None
        except pexpect.TIMEOUT:
            pass
    crash = find_crash_in_console_log(dut, log_offset)
    if crash:
        return SetupError(f"device crashed before commissioning: {crash}", crashed=True)
    return SetupError(f"device did not accept `{command}`")


def give_device_its_discriminator(dut: Dut, device_type: str) -> SetupError | None:
    """Replace the discriminator of the build on a device in its factory state.

    The shell is up only when a device type is created. Thus create it, store
    the discriminator, and put the device back in its factory state.
    """
    if DISCRIMINATOR == DEFAULT_DISCRIMINATOR:
        return None
    if not 0 <= DISCRIMINATOR <= MAX_DISCRIMINATOR:
        return SetupError(
            f"EMU_CERT_DISCRIMINATOR is not a discriminator: {DISCRIMINATOR}"
        )
    log_offset = len(read_console_log(dut))
    return (
        set_up_device(dut, device_type, log_offset)
        or set_device_discriminator(dut, log_offset)
        or clean_up_device(dut)
    )


def build_stopped_results(run: ScriptRun, stop: SetupError) -> list[dict]:
    """Results of a script that did not run because the device stopped it.

    Only a device type that the build cannot have is not a failure.
    """
    status = NOT_RUN if stop.unsupported else CRASH if stop.crashed else ERROR
    return [build_test_result(name, status, stop.reason) for name in run.tests]


def clean_up_device(dut: Dut) -> SetupError | None:
    """Put the device back in its factory state: no fabric, no device type.

    The setup of the next script confirms the result.
    """
    try:
        dut.serial.erase_partition(NVS_PARTITION)
        dut.serial.hard_reset()
    except (NotImplementedError, OSError, RuntimeError, ValueError) as e:
        return SetupError(f"device could not be put back in its factory state: {e}")
    return None


def run_script_on_clean_device(
    dut: Dut, device_type: str, command: list[str], storage_path: pathlib.Path
) -> ScriptOutcome:
    """Set up the device, run the script, then clean up the device.

    While the device is busy with a CASE handshake, do all three again.
    """
    log = ""
    for attempt in itertools.count(1):
        log_offset = len(read_console_log(dut))
        setup_error = set_up_device(dut, device_type, log_offset)
        if setup_error:
            return ScriptOutcome(log=log, stop=setup_error)

        # The admin of the last script is not known to a clean device.
        storage_path.unlink(missing_ok=True)
        output, timed_out = run_script_once(command)
        crash = find_crash_in_console_log(dut, log_offset)
        stop = clean_up_device(dut)
        storage_path.unlink(missing_ok=True)

        busy = device_was_busy(output) and not all_tests_passed(output)
        if not busy or timed_out or crash or stop or attempt > BUSY_RETRIES:
            return ScriptOutcome(log + output, output, timed_out, crash, stop)
        log += output + (
            "\n===== device busy with another CASE handshake, running the script"
            f" again on a clean device (attempt {attempt + 1} of {1 + BUSY_RETRIES})"
            " =====\n\n"
        )


def execute_script_run(
    dut: Dut,
    device_type: str,
    index: int,
    run: ScriptRun,
    extra_args: str,
    storage_path: pathlib.Path,
) -> tuple[list[dict], ScriptOutcome]:
    """Invoke one script on a clean device. Returns a result for each of its tests."""
    script = pathlib.Path(run.script).stem
    log_path = RESULTS_DIR / f"{device_type}.{index:02d}_{script}.log"

    start = time.monotonic()
    outcome = run_script_on_clean_device(
        dut, device_type, build_script_command(run, extra_args), storage_path
    )
    duration = time.monotonic() - start
    if outcome.log:
        log_path.write_text(outcome.log)
    output = outcome.output
    if output is None:
        return build_stopped_results(run, outcome.stop), outcome

    match = SUMMARY_PATTERN.search(output)
    counts = {k: int(v) for k, v in match.groupdict().items()} if match else {}
    commissioning_failure = COMMISSIONING_FAILURE_PATTERN.search(output)
    error = get_run_failure_reason(outcome.timed_out, counts, commissioning_failure)
    problems = parse_reported_problems(output)
    busy = device_was_busy(output)

    results = []
    for name, test_case in run.tests.items():
        if error:
            status, reason = ERROR, error
        else:
            status, reason = determine_test_status(output, test_case, counts)
            if busy and status not in NOT_FAILED:
                reason = f"device busy with another CASE handshake ({reason})"
        results.append(
            build_test_result(
                name,
                status,
                reason,
                test_case=test_case,
                duration_s=round(duration / len(run.tests), 1),
                counts=counts,
                problems=filter_problems_for_test(problems, test_case, status, run),
                log=log_path.name,
            )
        )
    if outcome.crash:
        mark_interrupted_tests_crashed(results, outcome.crash)
    return results, outcome


def run_all_tests(
    dut: Dut, device_type: str
) -> tuple[list[dict], str, SetupError | None]:
    """Run every script, each on a clean device.

    Returns the test results, the first crash line, if any, and why the
    scripts stopped early, if they did.
    """
    commissioning_args, runs = load_script_runs()
    storage_path = RESULTS_DIR / f"{device_type}_admin_storage.json"
    extra_args = (
        f"{commissioning_args} --discriminator {DISCRIMINATOR}"
        f" --storage-path {shlex.quote(str(storage_path))}"
    )

    results: list[dict] = []
    crash = ""
    stop = None
    # A failure to give the discriminator is a failed setup of the first script.
    setup_failure = give_device_its_discriminator(dut, device_type)
    for index, run in enumerate(runs, start=1):
        if stop:
            results += [build_not_run_result(name, stop.reason) for name in run.tests]
            continue
        if setup_failure:
            results += build_stopped_results(run, setup_failure)
            stop = setup_failure
            continue
        run_results, outcome = execute_script_run(
            dut, device_type, index, run, extra_args, storage_path
        )
        results += run_results
        crash = crash or outcome.crash
        stop = outcome.stop
    if stop and stop.crashed:
        crash = crash or stop.reason
    return results, crash, stop


def save_device_results(
    dut: Dut,
    device_type: str,
    results: list[dict],
    crash: str,
    setup_error: SetupError | None,
) -> None:
    """Save the device console log and the JSON result of the device type."""
    device_log = RESULTS_DIR / f"{device_type}.device.log"
    shutil.copy(dut.logfile, device_log)
    (RESULTS_DIR / f"{device_type}.json").write_text(
        json.dumps(
            {
                "device_type": device_type,
                "setup_error": setup_error.reason if setup_error else "",
                "crash": crash,
                "device_log": device_log.name,
                "tests": results,
            },
            indent=2,
        )
    )


@pytest.fixture
def test_case_name(request: pytest.FixtureRequest, target: str, config: str) -> str:
    """Name the junit case and the log directory after the device type."""
    device_type = request.node.callspec.params["device_type"]
    return f"{target}.{config}.{request.node.originalname}.{device_type}"


@pytest.mark.host_test
@pytest.mark.emu
@pytest.mark.esp32c3
@pytest.mark.parametrize("config", ["emu"], indirect=True)
@pytest.mark.parametrize("device_type", get_selected_device_types())
def test_certification(dut: Dut, device_type: str) -> None:
    RESULTS_DIR.mkdir(parents=True, exist_ok=True)
    write_environment_info(dut)

    results, crash, setup_error = run_all_tests(dut, device_type)

    save_device_results(dut, device_type, results, crash, setup_error)

    if setup_error and setup_error.unsupported:
        pytest.skip(f"{device_type}: {setup_error.reason}")
    not_passed = [
        f"{r['name']}: {r['status']}" for r in results if r["status"] not in NOT_FAILED
    ]
    assert not not_passed, f"{device_type}: {', '.join(not_passed)}"
