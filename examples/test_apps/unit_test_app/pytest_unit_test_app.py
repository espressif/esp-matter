# SPDX-FileCopyrightText: 2026 Espressif Systems (Shanghai) CO LTD
# SPDX-License-Identifier: Apache-2.0

import pytest
from pytest_embedded.dut import Dut


def run_group(dut: Dut, group: str, timeout: int = 120) -> None:
    """Run all Unity cases matching a group tag, then verify no failures.

    pytest-embedded records Unity results without raising on failure,
    so we check dut.testsuite afterwards to surface failures to pytest.
    """
    cases = [c for c in dut.test_menu if group in c.groups]
    assert cases, f'No cases for group "{group}" (parsed {len(dut.test_menu)} total)'

    dut.run_all_single_board_cases(group=group, timeout=timeout)

    failed = dut.testsuite.failed_cases
    if failed:
        names = [tc.name for tc in failed]
        pytest.fail(f"{len(failed)} failed in [{group}]: {', '.join(names)}")


@pytest.mark.host_test
@pytest.mark.emu
@pytest.mark.esp32c3
def test_get_val(dut: Dut) -> None:
    run_group(dut, "get_val")


@pytest.mark.host_test
@pytest.mark.emu
@pytest.mark.esp32c3
def test_get_val_type(dut: Dut) -> None:
    run_group(dut, "get_val_type")


@pytest.mark.host_test
@pytest.mark.emu
@pytest.mark.esp32c3
def test_attr_val_ember_buffer(dut: Dut) -> None:
    run_group(dut, "attr_val_ember_buffer")


@pytest.mark.host_test
@pytest.mark.emu
@pytest.mark.esp32c3
def test_ember_read_bounds(dut: Dut) -> None:
    run_group(dut, "ember_read_bounds")


@pytest.mark.host_test
@pytest.mark.emu
@pytest.mark.esp32c3
def test_ember_locate_metadata(dut: Dut) -> None:
    run_group(dut, "ember_locate_metadata")


@pytest.mark.host_test
@pytest.mark.emu
@pytest.mark.esp32c3
def test_update_report(dut: Dut) -> None:
    run_group(dut, "report")
    run_group(dut, "update")


@pytest.mark.host_test
@pytest.mark.emu
@pytest.mark.esp32c3
def test_write_post_update(dut: Dut) -> None:
    run_group(dut, "write_post_update")


@pytest.mark.host_test
@pytest.mark.emu
@pytest.mark.esp32c3
def test_client(dut: Dut) -> None:
    run_group(dut, "client")


@pytest.mark.host_test
@pytest.mark.emu
@pytest.mark.esp32c3
def test_jsontlv(dut: Dut) -> None:
    run_group(dut, "jsontlv")


@pytest.mark.host_test
@pytest.mark.emu
@pytest.mark.esp32c3
def test_lifecycle(dut: Dut) -> None:
    # 35 cases; headroom for loaded CI runners where emulation lags wall time
    run_group(dut, "cluster_lifecycle", timeout=300)


@pytest.mark.host_test
@pytest.mark.emu
@pytest.mark.esp32c3
def test_attribute_create_value_persistence(dut: Dut) -> None:
    """Runs TEST_CASE_MULTIPLE_STAGES cases (both stages, including across SW reset)."""
    dut.run_all_single_board_cases(
        name=["attribute::create preserves max value after reboot"],
        timeout=120,
    )
    failed = dut.testsuite.failed_cases
    if failed:
        names = [tc.name for tc in failed]
        pytest.fail(f"{len(failed)} failed: {', '.join(names)}")


@pytest.mark.host_test
@pytest.mark.emu
@pytest.mark.esp32c3
def test_optional_clusters(dut: Dut) -> None:
    run_group(dut, "optional_clusters")


@pytest.mark.host_test
@pytest.mark.emu
@pytest.mark.esp32c3
def test_bridge(dut: Dut) -> None:
    run_group(dut, "bridge")


@pytest.mark.host_test
@pytest.mark.emu
@pytest.mark.esp32c3
def test_event_info(dut: Dut) -> None:
    run_group(dut, "event_info")


@pytest.mark.host_test
@pytest.mark.emu
@pytest.mark.esp32c3
def test_ota_provider(dut: Dut) -> None:
    # The HTTPS cases do TLS handshakes with a server on the device itself
    run_group(dut, "ota_provider", timeout=300)


@pytest.mark.host_test
@pytest.mark.emu
@pytest.mark.esp32c3
def test_da_revocation(dut: Dut) -> None:
    run_group(dut, "da_revocation")


@pytest.mark.host_test
@pytest.mark.emu
@pytest.mark.esp32c3
def test_groupcast_sender(dut: Dut) -> None:
    run_group(dut, "groupcast_sender")


@pytest.mark.host_test
@pytest.mark.emu
@pytest.mark.esp32c3
def test_groupcast_listener(dut: Dut) -> None:
    run_group(dut, "groupcast_listener")


@pytest.mark.host_test
@pytest.mark.emu
@pytest.mark.esp32c3
def test_managed_internally(dut: Dut) -> None:
    run_group(dut, "managed_internally")


@pytest.mark.host_test
@pytest.mark.emu
@pytest.mark.esp32c3
def test_thermostat_suggestions(dut: Dut) -> None:
    run_group(dut, "thermostat_suggestions")
