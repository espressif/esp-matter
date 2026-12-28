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

"""Extract the pinned ESP32 SDK configuration for the managed component."""

from cmakelang.parse.statement_node import StatementNode

from utils.cmake import cmake_arguments, cmake_text, parse_cmake
from utils.execution import CodegenError


def _command_index(nodes, command, variable=None):
    matches = [
        index
        for index, node in enumerate(nodes)
        if isinstance(node, StatementNode)
        and node.get_funname() == command
        and (variable is None or cmake_arguments(node)[:1] == [variable])
    ]
    if len(matches) != 1:
        raise CodegenError(f"Expected one top-level SDK {command}({variable or ''})")
    return matches[0]


def sdk_config_bridge(upstream: str) -> str:
    nodes = parse_cmake(upstream).children
    registration = _command_index(nodes, "idf_component_register")
    start = _command_index(nodes, "set", "chip_gn_args")
    end = _command_index(nodes, "set", "args_gn_input")
    preludes = [
        node
        for node in nodes[:registration]
        if hasattr(node, "blocks")
        and node.blocks[0].open_stmt.get_funname() == "if"
        and cmake_arguments(node.blocks[0].open_stmt)
        == ["NOT", "CMAKE_BUILD_EARLY_EXPANSION"]
    ]
    if len(preludes) != 1 or not registration < start < end:
        raise CodegenError("Unsupported upstream CMake argument-bridge layout")
    prelude = "".join(
        cmake_text(node) for node in nodes[nodes.index(preludes[0]) : registration]
    ).rstrip()
    arguments = "".join(cmake_text(node) for node in nodes[start:end])
    return (
        "# Generated from the upstream ESP-IDF argument bridge.\n"
        "# SPDX-License-Identifier: Apache-2.0\n"
        f"{prelude}\n{arguments.rstrip()}\n"
    )
