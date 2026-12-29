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

import re

# Plugin init callback pattern
PLUGIN_CB_PATTERN = re.compile(r"\bvoid\s+Matter(\w+)PluginServerInitCallback\s*\(")

# Matches a delegate member field: <type containing Delegate> [&*] <var>delegate (e.g. mDelegate, appDelegate)
DELEGATE_MEMBER_RE = re.compile(r"[\w:]*Delegate\w*\s*[&*]\s*[a-z]*[Dd]elegate\b")

# Matches delegate accessor methods: Set/SetDefault/Get/WithDelegate
DELEGATE_METHOD_RE = re.compile(r"\b(SetDefault|Set|Get|With)Delegate\b")

# Skip delegates other than application cluster delegates
SKIP_DELEGATE_RE = re.compile(
    r"(?:"
    r"\b(?:(?:Timer|Fabric|PlatformManager|ConfigurationVersion)Delegate)\b|"
    r"PlatformManager\.|"
    r"RegisterPlatformDelegate|UnregisterPlatformDelegate"
    r")"
)

# Regex to capture case statements like case <attribute_name>:Id:
ATTRIBUTE_REGEX = re.compile(r"case\s+([\w:]+)(?:::Id)?:")

# Regex to capture Read, ReadAttribute, and ReadImpl functions
READ_FUNC_PATTERN = re.compile(
    r"(?:Read|ReadAttribute|ReadImpl)\s*\([^)]*\)\s*(?:const)?\s*(?:override)?\s*\{"
)

# Regex to capture attribute names like namespace <cluster_name> { inline constexpr AttributeId Id = <attribute_id>; }
ATTRIBUTE_PATTERN = re.compile(
    r"namespace\s+(\w+)\s*{[\s\n]*inline\s+constexpr\s+AttributeId\s+Id\s*=\s*([\w:]+);"
)
# Regex to capture command names like namespace <cluster_name> { inline constexpr CommandId Id = <command_id>; }
COMMAND_PATTERN = re.compile(
    r"namespace\s+(\w+)\s*{[\s\n]*inline\s+constexpr\s+CommandId\s+Id\s*=\s*([\w:]+);"
)
# Regex to capture event names like namespace <cluster_name> { inline constexpr EventId Id = <event_id>; }
EVENT_PATTERN = re.compile(
    r"namespace\s+(\w+)\s*{[\s\n]*inline\s+constexpr\s+EventId\s+Id\s*=\s*([\w:]+);"
)
# Regex to capture cluster id like inline constexpr ClusterId Id = <cluster_id>;
CLUSTER_ID_PATTERN = re.compile(r"inline\s+constexpr\s+ClusterId\s+Id\s*=\s*([\w:]+);")

# Search for these function names in server files for internally managed attributes
KEYWORDS = ["Read(", "ReadAttribute(", "ReadImpl("]

# Local mappings to override cluster names as per the Matter specification
local_mappings = {
    "dishwasher": "dish_washer",
    "dishwasher_alarm": "dish_washer_alarm",
    "dishwasher_mode": "dish_washer_mode",
    "ota_requestor": "ota_software_update_requestor",
    "ota_provider": "ota_software_update_provider",
    "group_key_mgmt": "group_key_management",
    "bindings": "binding",
    "boolean_state": "boolean_state_configuration",
    "wi_fi_network_diagnostics": "wifi_network_diagnostics",
    "wi_fi_network_management": "wifi_network_management",
}

# List of clusters to skip for delegate scanning
delegate_skip_list = [
    # ambient_context_sensing is still provisional.
    # TODO: Add its integration and remove this entry once it is final in the spec.
    "ambient_context_sensing",
    "ota_software_update_requestor",
    "bridged_device_basic_information",
    "identify",
]

# Clusters that esp-matter keeps on the ember path even though an upstream code-driven
# implementation exists. Removed from the auto-detected migrated set so the generator keeps
# emitting the ember plugin-init/function-list wiring for them.
force_ember_clusters = [
    # The code-driven DoorLockCluster is lock/unlock only; the ember DoorLockServer carries the
    # full user / credential / schedule management. Drop this once the code-driven cluster is
    # feature-complete upstream.
    "door_lock",
]

# Clusters esp-matter drives code-driven that upstream has not yet listed in config-data.yaml's
# CodeDrivenClusters (the per-variant list). Added to the migrated set so the generator emits the
# esp-matter init/shutdown wiring. Drop entries once upstream lists them. Names are esp cluster
# names (snake_case), matched against cluster.esp_name during parsing.
extra_code_driven_clusters = [
    "carbon_dioxide_concentration_measurement",
    "carbon_monoxide_concentration_measurement",
    "formaldehyde_concentration_measurement",
    "nitrogen_dioxide_concentration_measurement",
    "ozone_concentration_measurement",
    "pm10_concentration_measurement",
    "pm1_concentration_measurement",
    "pm2_5_concentration_measurement",
    "radon_concentration_measurement",
    "smoke_concentration_measurement",
    "total_volatile_organic_compounds_concentration_measurement",
]
