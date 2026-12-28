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

"""Publisher template rendering and CMake string quoting."""

from __future__ import annotations


from cmakelang import lex, parse
from cmakelang.common import InternalError, UserError
from cmakelang.parse.common import TreeNode
from cmakelang.parse.statement_node import StatementNode
from jinja2 import Environment, FileSystemLoader, StrictUndefined

from utils.execution import CodegenError
from utils.paths import TOOL_DIRECTORY


def parse_cmake(source: str):
    try:
        return parse.parse(lex.tokenize(source))
    except (InternalError, UserError, ValueError, IndexError) as error:
        raise CodegenError(f"Cannot parse SDK CMake: {error}") from error


def cmake_statements(node):
    if isinstance(node, StatementNode):
        yield node
    elif isinstance(node, TreeNode):
        for child in node.children:
            yield from cmake_statements(child)


def cmake_arguments(statement):
    return [token.spelling for token in statement.argtree.get_semantic_tokens()]


def cmake_text(node):
    return "".join(token.spelling for token in node.get_tokens())


def quote(text: str) -> str:
    # A semicolon is a list separator even inside quoted CMake strings. This
    # backend deliberately rejects it instead of changing GN string semantics.
    if any(char in text for char in (";", "\n", "\r", "\x00")):
        raise CodegenError(
            "CMake backend does not support semicolons/control characters in strings"
        )
    return (
        '"' + text.replace("\\", "\\\\").replace('"', '\\"').replace("$", "\\$") + '"'
    )


def format_call(name: str, arguments: list[str]) -> list[str]:
    """Wrap CMake argument tokens without splitting quoted values."""
    inline = f"{name}({' '.join(arguments)})"
    if len(inline) <= 88:
        return [inline]
    lines, row = [f"{name}("], "  "
    for argument in arguments:
        if row != "  " and len(row) + len(argument) + 1 > 88:
            lines.append(row)
            row = "  "
        row += (" " if row != "  " else "") + argument
    if row != "  ":
        lines.append(row)
    return [*lines, ")"]


def render_template(name: str, context: dict) -> str:
    environment = Environment(
        loader=FileSystemLoader(TOOL_DIRECTORY / "templates"),
        undefined=StrictUndefined,
        keep_trailing_newline=True,
        trim_blocks=True,
        lstrip_blocks=True,
        autoescape=False,
    )
    environment.filters["cmake"] = quote
    return environment.get_template(name).render(context)
