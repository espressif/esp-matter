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

"""Convert literal arguments from the upstream ESP-IDF bridge to CMake.

This file ships with the generated component. Only Python's standard library is
required; it neither imports publisher dependencies nor executes GN.
"""

import argparse
import json
from pathlib import Path
import re


def cmake_value(value):
    if isinstance(value, bool):
        value = "true" if value else "false"
    elif isinstance(value, int):
        value = str(value)
    elif isinstance(value, list):
        if not all(
            isinstance(item, str) and item and ";" not in item for item in value
        ):
            raise ValueError("Only nonempty string list elements are supported")
        value = ";".join(value)
    elif not isinstance(value, str):
        raise ValueError("GN arguments must be bool/int/string/string-list literals")
    elif ";" in value:
        raise ValueError("Semicolons in scalar strings are unsupported")
    if any(char in value for char in ("\n", "\r", "\x00")):
        raise ValueError("Control characters in GN arguments are unsupported")
    return (
        '"' + value.replace("\\", "\\\\").replace('"', '\\"').replace("$", "\\$") + '"'
    )


def convert(source):
    lines = []
    for number, line in enumerate(source.splitlines(), 1):
        line = line.strip()
        if not line or line == 'import("//args.gni")':
            continue
        match = re.fullmatch(r"([A-Za-z_]\w*)\s*=\s*(.+)", line)
        if not match:
            raise ValueError(f"Line {number}: unsupported argument syntax: {line}")
        # The bridge emits literals. Interpolation would require GN evaluation,
        # so fail rather than treating an expression as a frozen string.
        if "$" in match[2]:
            raise ValueError(f"Line {number}: GN interpolation is unsupported")
        try:
            value = json.loads(match[2])
        except json.JSONDecodeError as error:
            raise ValueError(f"Line {number}: expected a GN literal") from error
        lines.append(f"set(MC_GN_{match[1]} {cmake_value(value)})")
    return "\n".join(lines) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("output", type=Path)
    arguments = parser.parse_args()
    try:
        result = convert(arguments.input.read_text())
    except ValueError as error:
        parser.exit(1, f"argument bridge: {error}\n")
    arguments.output.write_text(result)


if __name__ == "__main__":
    main()
