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
from typing import Dict, FrozenSet, Tuple

from utils.conversion_utils import convert_to_int


# ── Cluster-level skip / include sets (keyed by cluster ID) ─────────────────

COMMAND_CALLBACK_SKIP: FrozenSet[int] = frozenset(
    [
        0x0039,  # bridged_device_basic_information
        0x0450,  # network_identity_management
        0x0064,  # temperature_alarm
    ]
)

# TODO: To be removed once the delegate callback is present in the codebase
# connectedhomeip/src/app/clusters/mode-select/
DELEGATE_CALLBACK_INCLUDE: FrozenSet[int] = frozenset(
    [
        0x0050,  # mode_select
    ]
)

# Clusters that upstream flags as delegate-bearing (present in delegate_clusters.json) but for
# which esp-matter has no hand-written DelegateInitCB in esp_matter_delegate_callbacks.{h,cpp}.
# Emitting the delegate block would reference an undeclared symbol, so suppress it; create() still
# null-guards config->delegate, matching the pre-1.7 behaviour where these clusters had no delegate.
# Remove an entry once esp-matter implements (and declares) that cluster's delegate callback.
DELEGATE_CALLBACK_SKIP: FrozenSet[int] = frozenset(
    [
        0x0063,  # thermostat_mode
        0x0064,  # temperature_alarm
        0x00A1,  # electrical_alarm
        0x00A3,  # electrical_protection_alarm
        0x0204,  # thermostat_user_interface_configuration
        0x0205,  # humidistat
        0x0432,  # ambient_sensing_union
        0x0511,  # media_file_management
        0x0512,  # audio_control
        0x0557,  # av_analysis
    ]
)

PLUGIN_CALLBACK_SKIP: FrozenSet[int] = frozenset(
    [
        0x0046,  # icd_management
    ]
)


# ── Cluster display name overrides ──────────────────────────────────────────
# (cluster_id, original_name_key, corrected_name)
_CLUSTER_NAME_OVERRIDE_DEFS = (
    (0x003E, "Node Operational Credentials", "Operational Credentials"),
    (0x0096, "Demand Response and Load Control", "Demand Response Load Control"),
    (0x0503, "WakeOnLAN", "Wake on LAN"),
    (0x0006, "OnOff", "On/Off"),
    (0x005D, "Dishwasher Alarm", "Dish Washer Alarm"),
    (0x0059, "Dishwasher Mode", "Dish Washer Mode"),
    (0x0036, "Wi-Fi Network Diagnostics", "WiFi Network Diagnostics"),
    (0x0451, "Wi-Fi Network Management", "WiFi Network Management"),
)

CLUSTER_NAME_OVERRIDES: Dict[int, str] = {
    cid: corrected for cid, _, corrected in _CLUSTER_NAME_OVERRIDE_DEFS
}

_CLUSTER_NAME_OVERRIDES_BY_NAME: Dict[str, str] = {
    orig: corrected for _, orig, corrected in _CLUSTER_NAME_OVERRIDE_DEFS
}


# ── Feature name overrides ──────────────────────────────────────────────────
# (cluster_id, feature_id, original_name, corrected_name)
_FEATURE_NAME_OVERRIDE_DEFS = (
    (0x0101, 0x0010, "WeekDayAccessSchedules", "weekday_access_schedules"),  # Door Lock
    (0x0202, 0x0002, "Auto", "fan_auto"),  # Fan Control
)

FEATURE_NAME_OVERRIDES: Dict[Tuple[int, int], str] = {
    (cid, fid): corrected for cid, fid, _, corrected in _FEATURE_NAME_OVERRIDE_DEFS
}

_FEATURE_NAME_OVERRIDES_BY_NAME: Dict[str, str] = {
    orig: corrected for _, _, orig, corrected in _FEATURE_NAME_OVERRIDE_DEFS
}


# ── Device type name overrides ──────────────────────────────────────────────
# (device_id, original_name, corrected_name)
_DEVICE_NAME_OVERRIDE_DEFS = ((0x0075, "Dishwasher", "Dish Washer"),)

DEVICE_NAME_OVERRIDES: Dict[int, str] = {
    did: corrected for did, _, corrected in _DEVICE_NAME_OVERRIDE_DEFS
}

_DEVICE_NAME_OVERRIDES_BY_NAME: Dict[str, str] = {
    orig: corrected for _, orig, corrected in _DEVICE_NAME_OVERRIDE_DEFS
}


# ── Element name overrides (attribute/command/event name corrections) ───────
# (cluster_id, element_id, original_name, corrected_name)
_ELEMENT_NAME_OVERRIDE_DEFS = (
    (
        0x0101,
        0x0033,
        "RequirePINforRemoteOperation",
        "require_pin_for_remote_operation",
    ),  # Door Lock
    (0x0099, 0x0026, "NextChargeTargetSoC", "next_charge_target_soc"),  # Energy EVSE
)

ELEMENT_NAME_OVERRIDES: Dict[Tuple[int, int], str] = {
    (cid, eid): corrected for cid, eid, _, corrected in _ELEMENT_NAME_OVERRIDE_DEFS
}

_ELEMENT_NAME_OVERRIDES_BY_NAME: Dict[str, str] = {
    orig: corrected for _, _, orig, corrected in _ELEMENT_NAME_OVERRIDE_DEFS
}


# ── Skip internally managed attribute flag ──────────────────────────────────
# cluster_id -> frozenset of attribute_ids to skip
SKIP_INTERNALLY_MANAGED_ATTRIBUTE_FLAG: Dict[int, FrozenSet[int]] = {
    0x0046: frozenset(  # icd_management
        [
            0x0006,  # user_active_mode_trigger_hint
            0x0007,  # user_active_mode_trigger_instruction
        ]
    ),
    0x0062: frozenset(  # scenes_management
        [
            0x0001,  # scene_table_size
        ]
    ),
    0x0201: frozenset(  # thermostat
        [
            0x0000,  # local_temperature
            0x001A,  # remote_sensing
        ]
    ),
    0x005B: frozenset(  # air_quality
        [
            0x0000,  # air_quality
        ]
    ),
}


# ── Skip internally managed flag for a whole cluster, with per-attribute exceptions ─────────
# cluster_id -> attribute_ids that stay internally managed despite the cluster-wide skip.
# Door Lock keeps the ember DoorLockServer because the code-driven cluster does not yet cover user
# and credential management, so its attributes stay writable through esp_matter::attribute::update()
# -- EXCEPT the Aliro attributes, which the Aliro feature owns and the legacy data model keeps
# internally managed. Keeping them internal here matches the legacy data model.
SKIP_INTERNALLY_MANAGED_CLUSTER: Dict[int, FrozenSet[int]] = {
    0x0101: frozenset(  # door_lock -> keep the Aliro attributes internally managed
        [
            0x0080,  # aliro_reader_verification_key
            0x0081,  # aliro_reader_group_identifier
            0x0082,  # aliro_reader_group_sub_identifier
            0x0083,  # aliro_expedited_transaction_supported_protocol_versions
            0x0084,  # aliro_group_resolving_key
            0x0085,  # aliro_supported_bleuwb_protocol_versions
            0x0086,  # aliro_ble_advertising_version
            0x0087,  # number_of_aliro_credential_issuer_keys_supported
            0x0088,  # number_of_aliro_endpoint_keys_supported
        ]
    ),
}


# ── C++ reserved words (name-based — not cluster/element related) ───────────
# can grow over time as we observe more reserved words in the codebase
_RESERVED_WORDS_OBSERVED_IN_PRACTICE: FrozenSet[str] = frozenset(
    word.lower()
    for word in [
        "auto",
        "switch",
    ]
)


# ── Public API ──────────────────────────────────────────────────────────────


def normalize_cluster_display_name(cluster_name: str, cluster_id: str = None) -> str:
    """Normalize a cluster display name. Uses ID-based lookup when cluster_id is provided,
    falls back to name-based lookup otherwise."""
    if cluster_id is not None:
        cid = convert_to_int(cluster_id)
        if cid in CLUSTER_NAME_OVERRIDES:
            return CLUSTER_NAME_OVERRIDES[cid]
    return _CLUSTER_NAME_OVERRIDES_BY_NAME.get(cluster_name, cluster_name)


def normalize_feature_name(
    feature_name: str, cluster_id: str = None, feature_id: str = None
) -> str:
    """Normalize a feature name. Uses ID-based lookup when both cluster_id and feature_id
    are provided, falls back to name-based lookup otherwise."""
    if cluster_id is not None and feature_id is not None:
        key = (convert_to_int(cluster_id), convert_to_int(feature_id))
        if key in FEATURE_NAME_OVERRIDES:
            return FEATURE_NAME_OVERRIDES[key]
    return _FEATURE_NAME_OVERRIDES_BY_NAME.get(feature_name, feature_name)


def normalize_device_type_name(device_type_name: str, device_id: str = None) -> str:
    """Normalize a device type name. Uses ID-based lookup when device_id is provided,
    falls back to name-based lookup otherwise."""
    if device_id is not None:
        did = convert_to_int(device_id)
        if did in DEVICE_NAME_OVERRIDES:
            return DEVICE_NAME_OVERRIDES[did]
    return _DEVICE_NAME_OVERRIDES_BY_NAME.get(device_type_name, device_type_name)


def normalize_element_name(
    element_name: str, cluster_id: str = None, element_id: str = None
) -> str:
    """Normalize an element name. Uses ID-based lookup when both cluster_id and element_id
    are provided, falls back to name-based lookup otherwise."""
    if cluster_id is not None and element_id is not None:
        key = (convert_to_int(cluster_id), convert_to_int(element_id))
        if key in ELEMENT_NAME_OVERRIDES:
            return ELEMENT_NAME_OVERRIDES[key]
    return _ELEMENT_NAME_OVERRIDES_BY_NAME.get(element_name, element_name)


def is_cpp_reserved_word(cpp_name: str) -> bool:
    return cpp_name.lower() in _RESERVED_WORDS_OBSERVED_IN_PRACTICE


def should_skip_cluster_command_callbacks(cluster_id: str) -> bool:
    return convert_to_int(cluster_id) in COMMAND_CALLBACK_SKIP


def should_include_delegate_callback(cluster_id: str) -> bool:
    return convert_to_int(cluster_id) in DELEGATE_CALLBACK_INCLUDE


def should_skip_delegate_callback(cluster_id: str) -> bool:
    return convert_to_int(cluster_id) in DELEGATE_CALLBACK_SKIP


def should_skip_plugin_callback(cluster_id: str) -> bool:
    return convert_to_int(cluster_id) in PLUGIN_CALLBACK_SKIP


def should_skip_internally_managed_flag(cluster_id: str, attribute_id: str) -> bool:
    cid = convert_to_int(cluster_id)
    if cid in SKIP_INTERNALLY_MANAGED_CLUSTER:
        # Skip the flag for every attribute in the cluster except the kept exceptions.
        return convert_to_int(attribute_id) not in SKIP_INTERNALLY_MANAGED_CLUSTER[cid]
    if cid not in SKIP_INTERNALLY_MANAGED_ATTRIBUTE_FLAG:
        return False
    return convert_to_int(attribute_id) in SKIP_INTERNALLY_MANAGED_ATTRIBUTE_FLAG[cid]
