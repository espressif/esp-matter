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

"""
Tests for the global elements (globals/*.xml):
  - xml_parser.py      (load_globals)
  - cluster_parser.py  (atomic write commands for clusters with atomic-write attributes)
"""

import os
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from xml_processing.cluster_parser import ClusterParser  # noqa: E402
from xml_processing.parse_context import ClusterParseContext  # noqa: E402
from xml_processing.xml_parser import load_globals  # noqa: E402

GLOBALS = {
    "Commands.xml": """<commands>
  <command id="0xFD" name="AtomicResponse" direction="responseFromServer">
    <mandatoryConform><condition name="AtomicRequest"/></mandatoryConform>
  </command>
  <command id="0xFE" name="AtomicRequest" direction="commandToServer" response="AtomicResponse">
    <describedConform/>
  </command>
  <command id="0xF0" name="Other" direction="commandToServer"><mandatoryConform/></command>
</commands>""",
    "Enums.xml": '<enums><enum name="AtomicRequestTypeEnum"/></enums>',
}

# Like the thermostat: atomic-write attributes of two features, and a provisional one
CLUSTER = """<cluster id="0xFF00" name="Atomic Test" revision="1">
  <classification hierarchy="base" role="application" picsCode="ATT" scope="Endpoint"/>
  <features>
    <feature bit="0" code="PRST" name="Presets" summary="presets"><optionalConform/></feature>
    <feature bit="1" code="SCHD" name="Schedules" summary="schedules"><optionalConform/></feature>
    <feature bit="2" code="SENS" name="Sensors" summary="sensors"><provisionalConform/></feature>
  </features>
  <attributes>
    <attribute id="0x0050" name="Presets" type="list"><access read="true" write="true"/>
      <quality atomicWrite="true"/><mandatoryConform><feature name="PRST"/></mandatoryConform></attribute>
    <attribute id="0x0051" name="Schedules" type="list"><access read="true" write="true"/>
      <quality atomicWrite="true"/><mandatoryConform><feature name="SCHD"/></mandatoryConform></attribute>
    <attribute id="0x005D" name="SensorSchedule" type="list"><access read="true" write="true"/>
      <quality atomicWrite="true"/>
      <otherwiseConform><provisionalConform/><mandatoryConform><feature name="SENS"/></mandatoryConform></otherwiseConform>
    </attribute>
  </attributes>
</cluster>"""


class TestGlobalElements(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        for file_name, content in GLOBALS.items():
            with open(os.path.join(cls.tmp.name, file_name), "w") as f:
                f.write(content)
        cls.global_elements = load_globals(cls.tmp.name)

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def _parse(self, xml):
        context = ClusterParseContext(
            delegate_clusters=[],
            plugin_init_cb_clusters=[],
            migrated_clusters=[],
            zap_filter_list={},
            internally_managed_attributes={},
        )
        parser = ClusterParser(self.global_elements)
        cluster = parser.parse(
            "test.xml", "", None, context=context, root=ET.fromstring(xml)
        )[0]
        return cluster, {cmd.name: cmd for cmd in cluster.commands}

    def test_load_globals(self):
        self.assertEqual(
            {"AtomicResponse", "AtomicRequest", "Other"},
            set(self.global_elements["command"]),
        )
        self.assertEqual({"AtomicRequestTypeEnum"}, set(self.global_elements["enum"]))
        self.assertEqual({}, load_globals(os.path.join(self.tmp.name, "missing")))

    def test_atomic_write_attributes_add_global_commands(self):
        cluster, commands = self._parse(CLUSTER)
        # Mandatory when Presets or Schedules is; the provisional SensorSchedule is not generated
        expected = {
            "type": "mandatory",
            "condition": {"or": [{"feature": "presets"}, {"feature": "schedules"}]},
        }
        self.assertEqual(expected, commands["AtomicRequest"].conformance.to_dict())
        self.assertEqual(expected, commands["AtomicResponse"].conformance.to_dict())
        self.assertNotIn("Other", commands)
        presets = next(
            feature for feature in cluster.features if feature.name == "Presets"
        )
        self.assertIn("AtomicRequest", {cmd.name for cmd in presets.command_set})

    def test_cluster_without_atomic_write_attributes(self):
        _, commands = self._parse(CLUSTER.replace('<quality atomicWrite="true"/>', ""))
        self.assertNotIn("AtomicRequest", commands)
        self.assertNotIn("AtomicResponse", commands)


if __name__ == "__main__":
    unittest.main()
