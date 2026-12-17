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

"""Compile selected GN target bodies into configuration-sensitive CMake.

GN is needed by the publisher only. Target functions consume normalized,
validated inputs supplied directly or by the generated argument resolver.
"""

from __future__ import annotations

from dataclasses import dataclass
import json
from pathlib import Path
import re

from utils.cmake import format_call, quote
from utils.execution import CodegenError, run


def gn_json(gn: str, root: Path, *arguments: str):
    output = run([gn, *arguments, f"--root={root}"])
    try:
        return json.loads(output)
    except json.JSONDecodeError as error:
        raise CodegenError(f"GN did not return clean JSON: {output[:300]}") from error


def walk(node):
    yield node
    for child in node.get("child", []):
        yield from walk(child)


def assigned_names(node) -> set[str]:
    return {
        item["child"][0]["value"]
        for item in walk(node)
        if item["type"] == "BINARY"
        and item["value"] in ("=", "+=", "-=")
        and item["child"][0]["type"] == "IDENTIFIER"
    }


def literal_list(node):
    if node["type"] == "LIST":
        return node.get("child", [])
    if node["type"] == "BINARY" and node["value"] == "+":
        left, right = (literal_list(child) for child in node["child"])
        if left is not None and right is not None:
            return left + right
    return None


def string_parts(literal: str) -> list[tuple[str, str]]:
    """Decode GN strings without treating CMake syntax as source code."""
    if not literal.startswith('"') or not literal.endswith('"'):
        raise CodegenError(f"Expected a GN string, got {literal}")
    parts = []
    text = ""
    source = literal[1:-1]
    index = 0
    while index < len(source):
        char = source[index]
        if char == "\\":
            index += 1
            if index >= len(source) or source[index] not in ("\\", '"', "$"):
                raise CodegenError(f"Unsupported GN string escape: {literal}")
            text += source[index]
        elif char == "$":
            if text:
                parts.append(("text", text))
                text = ""
            match = re.match(r"\$(?:\{([A-Za-z_]\w*)\}|([A-Za-z_]\w*))", source[index:])
            if not match or match.group(2) == "0x" or source[index:].startswith("$0x"):
                raise CodegenError(f"Unsupported GN interpolation: {literal}")
            parts.append(("variable", match.group(1) or match.group(2)))
            index += len(match.group(0)) - 1
        else:
            text += char
        index += 1
    if text or not parts:
        parts.append(("text", text))
    return parts


def references(node) -> set[str]:
    # Assignment destinations are not reads, but +=/-= read their old value.
    def read(item):
        if item["type"] == "FUNCTION" and item["value"] == "foreach":
            arguments, body = item["child"]
            iterator, values = arguments["child"]
            return read(values) | (read(body) - {iterator["value"]})
        if item["type"] == "BINARY" and item["value"] in ("=", "+=", "-="):
            result = read(item["child"][1])
            if item["value"] != "=":
                result |= read(item["child"][0])
            return result
        if item["type"] == "IDENTIFIER":
            return {item["value"]}
        if item["type"] == "LITERAL" and item["value"].startswith('"'):
            return {
                value
                for kind, value in string_parts(item["value"])
                if kind == "variable"
            }
        return set().union(*(read(child) for child in item.get("child", [])))

    return read(node)


def input_type(value: str) -> str:
    if value in ("true", "false"):
        return "bool"
    if re.fullmatch(r"-?(?:0|[1-9][0-9]*)", value):
        return "int"
    if value.startswith('"') and value.endswith('"'):
        return "string"
    if value.startswith("[") and value.endswith("]"):
        return "list"
    raise CodegenError(f"Unsupported input type: {value}")


@dataclass(frozen=True)
class Value:
    variable: str
    kind: str
    quoted: str | None = None

    @property
    def expansion(self) -> str:
        return self.reference[1:-1]

    @property
    def reference(self) -> str:
        return self.quoted if self.quoted is not None else '"${' + self.variable + '}"'


class Compiler:
    def __init__(self, label: str, path: str, body, guards, arguments):
        self.label = label
        self.path = path
        self.body = body
        self.guards = guards
        self.arguments = arguments
        self.locals = assigned_names(body)
        self.values: dict[str, Value] = {}
        self.inputs: dict[str, str] = {}
        self.input_values: dict[str, Value] = {}
        self.lines: list[str] = []
        self.counter = 0

    def fail(self, node, message: str):
        line = node.get("location", {}).get("begin_line", "?")
        raise CodegenError(f"{self.path}:{line}: {message}")

    def declare_args(self, node):
        self.fail(node, "declare_args is unsupported in this scope")

    def emit(self, text: str):
        self.lines.append("  " + text)

    def new_value(self, kind: str, destination: str | None = None) -> Value:
        if destination is None:
            self.counter += 1
            destination = f"_mc_value_{self.counter}"
        return Value(destination, kind)

    def identifier(self, node) -> Value:
        name = node["value"]
        if name in self.values:
            value = self.values[name]
            if name in self.locals:
                self.emit(
                    f"_managed_component_require_defined({quote(value.variable)} "
                    f"{quote(self.path + ': undefined conditional binding ' + name)})"
                )
            return value
        if name in self.locals and name not in self.arguments:
            self.fail(node, f"{name} is read before its first assignment")
        if name not in self.arguments:
            self.fail(
                node,
                f"{name} is not a declared GN argument; default/import resolution is required",
            )
        if name in self.input_values:
            return self.input_values[name]
        metadata = self.arguments[name]
        kind = metadata.get("type") or input_type(metadata["default"]["value"])
        self.inputs[name] = kind
        # Assignments copy inputs into owned local slots.
        value = Value(f"MC_GN_{name}", kind)
        self.input_values[name] = value
        return value

    def expression(self, node, destination: str | None = None) -> Value:
        kind = node["type"]
        token = node.get("value", "")
        children = node.get("child", [])
        if kind == "FUNCTION" and token == "rebase_path":
            arguments = [self.expression(item) for item in children[0]["child"]]
            if len(arguments) != 2 or any(item.kind != "string" for item in arguments):
                self.fail(node, "rebase_path requires a path and an absolute base")
            value = self.new_value("string", destination)
            self.emit(
                f"file(RELATIVE_PATH {value.variable} {arguments[1].reference} {arguments[0].reference})"
            )
            return value
        if kind == "FUNCTION" and token == "string_replace":
            arguments = [self.expression(item) for item in children[0]["child"]]
            if len(arguments) != 3 or any(item.kind != "string" for item in arguments):
                self.fail(node, "string_replace requires three strings")
            value = self.new_value("string", destination)
            self.emit(
                f"string(REPLACE {arguments[1].reference} {arguments[2].reference} {value.variable} {arguments[0].reference})"
            )
            return value
        if kind == "IDENTIFIER":
            return self.identifier(node)
        if kind == "LITERAL":
            if token in ("true", "false") or re.fullmatch(
                r"-?(?:0|[1-9][0-9]*)", token
            ):
                return Value("", input_type(token), quote(token))
            if token.startswith('"'):
                return self.string_value(node)[0]
        elements = literal_list(node)
        if elements is not None:
            value = self.new_value("list", destination)
            items = self.list_items(elements)
            self.emit(f"set({value.variable} {' '.join(items)})")
            return value
        if kind == "UNARY" and token == "-":
            item = self.expression(children[0])
            if item.kind != "int":
                self.fail(node, "Numeric negation requires an integer")
            value = self.new_value("int", destination)
            self.emit(f'math(EXPR {value.variable} "-{item.expansion}")')
            return value
        if (kind == "UNARY" and token == "!") or (
            kind == "BINARY" and token in ("==", "!=")
        ):
            left = self.expression(children[0])
            if kind == "UNARY":
                if left.kind != "bool":
                    self.fail(node, "Logical negation requires a boolean")
                right = Value("", "bool", quote("true"))
                operator = "!="
            else:
                right = self.expression(children[1])
                if left.kind != right.kind:
                    self.fail(node, "Mixed-type expressions are unsupported")
                operator = token
            value = self.new_value("bool", destination)
            self.emit(
                f"_managed_component_compare_values({left.reference} {right.reference} {quote(operator)} {value.variable})"
            )
            return value
        if kind == "BINARY":
            if token in ("&&", "||"):
                condition = self.condition(
                    children[0], "Logical operations require booleans"
                )
                # Emit the RHS inside the appropriate branch: GN short-circuits.
                result = self.new_value("bool", destination)
                initial = "false" if token == "&&" else "true"
                self.emit(f"set({result.variable} {initial})")
                if token == "||":
                    condition = f"NOT ({condition})"
                self.emit(f"if({condition})")
                right = self.expression(children[1])
                if right.kind != "bool":
                    self.fail(node, "Logical operations require booleans")
                self.emit(f"set({result.variable} {right.reference})")
                self.emit("endif()")
                return result
            left = self.expression(children[0])
            right = self.expression(children[1])
            if left.kind != right.kind:
                self.fail(node, "Mixed-type expressions are unsupported")
            if token in ("<", ">", "<=", ">=") and left.kind == "int":
                value = self.new_value("bool", destination)
                self.emit(
                    f"_managed_component_compare_integers({left.reference} {right.reference} {quote(token)} {value.variable})"
                )
                return value
            if token in ("+", "-", "*", "/", "%") and left.kind == "int":
                value = self.new_value("int", destination)
                self.emit(
                    f'math(EXPR {value.variable} "{left.expansion} {token} {right.expansion}")'
                )
                return value
            if token == "+" and left.kind in ("string", "list"):
                value = self.new_value(left.kind, destination)
                self.emit(f"set({value.variable} {left.reference})")
                command = "string(APPEND" if left.kind == "string" else "list(APPEND"
                argument = right.reference if left.kind == "string" else right.expansion
                self.emit(f"{command} {value.variable} {argument})")
                return value
        self.fail(node, f"Unsupported expression {kind} {token!r}")

    def string_value(self, node):
        parts = string_parts(node["value"])
        arguments = []
        for kind, text in parts:
            if kind == "text":
                arguments.append(quote(text))
            else:
                item = self.expression(
                    {
                        "type": "IDENTIFIER",
                        "value": text,
                        "location": node.get("location", {}),
                    }
                )
                if item.kind == "list":
                    self.fail(node, "Interpolating a list is unsupported")
                arguments.append(item.reference)
        # Each fragment is already quoted/escaped; native CMake interpolation
        # combines their contents without an intermediate string variable.
        reference = '"' + "".join(argument[1:-1] for argument in arguments) + '"'
        return Value("", "string", reference), any(
            kind == "text" and text for kind, text in parts
        )

    def list_items(self, nodes):
        items = []
        for node in nodes:
            if node["type"] == "BLOCK_COMMENT":
                continue
            if node["type"] == "LITERAL" and node["value"].startswith('"'):
                item, nonempty = self.string_value(node)
            else:
                item, nonempty = self.expression(node), False
            if item.kind != "string":
                self.fail(node, "Only string lists are supported")
            if item.reference == '""':
                self.fail(node, "Empty string list elements are unsupported")
            if not nonempty:
                self.emit(
                    f"_managed_component_require_list_item({item.reference} {quote(self.path)})"
                )
            items.append(item.reference)
        return items

    def condition(self, node, error="Conditions require booleans") -> str:
        children = node.get("child", [])
        token = node.get("value")
        if node["type"] == "UNARY" and token == "!":
            condition = self.condition(
                children[0], "Logical negation requires a boolean"
            )
            return f"NOT ({condition})"
        if node["type"] == "BINARY" and token in ("==", "!="):
            left = self.expression(children[0])
            right = self.expression(children[1])
            if left.kind != right.kind:
                self.fail(node, "Mixed-type expressions are unsupported")
            condition = f"{left.reference} STREQUAL {right.reference}"
            return f"NOT ({condition})" if token == "!=" else condition
        value = self.expression(node)
        if value.kind != "bool":
            self.fail(node, error)
        return f'{value.reference} STREQUAL "true"'

    def statements(self, block):
        nodes = [
            node for node in block.get("child", []) if node["type"] != "BLOCK_COMMENT"
        ]
        if nodes:
            line = nodes[0].get("location", {}).get("begin_line", "?")
            self.emit(f"# {self.path}:{line}")
        for node in nodes:
            kind = node["type"]
            children = node.get("child", [])
            if kind == "CONDITION":
                condition = self.condition(children[0])
                before = self.values.copy()
                start = len(self.lines)
                self.statements(children[1])
                then_lines = self.lines[start:]
                del self.lines[start:]
                then_values = self.values.copy()
                self.values = before.copy()
                if len(children) == 3:
                    other = children[2]
                    self.statements(
                        {"child": [other]} if other["type"] == "CONDITION" else other
                    )
                else_lines = self.lines[start:]
                del self.lines[start:]
                else_values = self.values.copy()
                merged = before.copy()
                for name in sorted((set(then_values) | set(else_values)) - set(before)):
                    left, right = then_values.get(name), else_values.get(name)
                    if name in self.arguments and (left is None or right is None):
                        self.values = before.copy()
                        inherited = self.identifier(
                            {
                                "type": "IDENTIFIER",
                                "value": name,
                                "location": node.get("location", {}),
                            }
                        )
                        left = left or inherited
                        right = right or inherited
                    if left and right and left.kind != right.kind:
                        self.fail(node, f"Conditional binding changes type: {name}")
                    slot = self.new_value((left or right).kind)
                    self.emit(f"unset({slot.variable})")
                    if left:
                        then_lines.append(f"  set({slot.variable} {left.reference})")
                    if right:
                        else_lines.append(f"  set({slot.variable} {right.reference})")
                    merged[name] = slot
                self.emit(f"if({condition})")
                self.lines.extend(then_lines)
                if else_lines:
                    self.emit("else()")
                    self.lines.extend(else_lines)
                self.emit("endif()")
                self.values = merged
            elif kind == "FUNCTION" and node["value"] == "foreach":
                arguments = children[0]["child"]
                if len(arguments) != 2 or arguments[0]["type"] != "IDENTIFIER":
                    self.fail(node, "Unsupported foreach binding")
                values = self.expression(arguments[1])
                if values.kind != "list":
                    self.fail(node, "foreach requires a list")
                before = self.values.copy()
                iterator = self.new_value("string")
                self.values[arguments[0]["value"]] = iterator
                self.emit(f"foreach({iterator.variable} IN LISTS {values.variable})")
                self.statements(children[1])
                self.emit("endforeach()")
                self.values = before
            elif kind == "FUNCTION" and node["value"] == "declare_args":
                self.declare_args(node)
            elif kind == "BINARY" and node["value"] in ("=", "+=", "-="):
                if children[0]["type"] != "IDENTIFIER":
                    self.fail(node, "Assignment requires a simple identifier")
                name = children[0]["value"]
                operator = node["value"]
                elements = (
                    literal_list(children[1]) if operator in ("=", "+=") else None
                )
                items = self.list_items(elements) if elements is not None else None
                target = self.values.get(name)
                # Self-reassignment needs a snapshot; other scalar expressions
                # can write directly into an existing binding. Lists retain GN checks.
                destination = None
                if operator == "=" and items is None:
                    if target is None:
                        destination = self.new_value("").variable
                    elif target.kind != "list" and name not in references(children[1]):
                        destination = target.variable
                item = (
                    self.expression(children[1], destination) if items is None else None
                )
                item_kind = "list" if items is not None else item.kind
                replacing_local = target is not None
                if target is None:
                    if operator != "=":
                        inherited = self.identifier(children[0])
                        target = self.new_value(inherited.kind)
                        self.emit(f"set({target.variable} {inherited.reference})")
                    elif destination is not None:
                        target = Value(destination, item_kind)
                    else:
                        target = self.new_value(item_kind)
                    self.values[name] = target
                if target.kind != item_kind:
                    self.fail(node, f"Type-changing assignment to {name}")
                if operator == "=":
                    if destination is not None and item.variable == destination:
                        continue
                    argument = (
                        (" ".join(items) or '""')
                        if items is not None
                        else item.reference
                    )
                    if replacing_local and item_kind == "list":
                        reason = quote(
                            self.path + ": replacing a nonempty GN list is forbidden"
                        )
                        self.emit(
                            f"_managed_component_assign_list({target.variable} {reason} {argument})"
                        )
                    else:
                        self.emit(f"set({target.variable} {argument})")
                elif item_kind in ("string", "list") and operator == "+=":
                    command = (
                        "string(APPEND" if item_kind == "string" else "list(APPEND"
                    )
                    if items is not None:
                        argument = " ".join(items)
                    elif item_kind == "string":
                        argument = item.reference
                    else:
                        argument = item.expansion
                    self.emit(f"{command} {target.variable} {argument})")
                elif item_kind == "list" and operator == "-=":
                    self.emit(f"foreach(_mc_remove IN LISTS {item.variable})")
                    self.emit(
                        f'list(FIND {target.variable} "${{_mc_remove}}" _mc_index)'
                    )
                    self.emit("if(_mc_index EQUAL -1)")
                    self.emit(
                        f"message(FATAL_ERROR {quote(self.path + ': GN list subtraction removes an absent item')})"
                    )
                    self.emit("endif()")
                    self.emit(f'list(REMOVE_ITEM {target.variable} "${{_mc_remove}}")')
                    self.emit("endforeach()")
                else:
                    self.fail(
                        node,
                        f"Unsupported assignment operator {operator} for {item_kind}",
                    )
            elif kind == "FUNCTION" and node["value"] == "assert":
                arguments = children[0]["child"]
                condition = self.condition(arguments[0], "Assertions require booleans")
                self.emit(f"if(NOT ({condition}))")
                message = f"{self.path}:{node['location']['begin_line']}: upstream GN assertion failed"
                self.emit(f"message(FATAL_ERROR {quote(message)})")
                self.emit("endif()")
            else:
                self.fail(
                    node, f"Unsupported statement {kind} {node.get('value', '')!r}"
                )

    def compile(self):
        for condition, expected in self.guards:
            test = self.condition(condition, "Target guards require booleans")
            if expected:
                test = f"NOT ({test})"
            self.emit(f"if({test})")
            self.emit("set(${output_prefix}_enabled false PARENT_SCOPE)")
            self.emit("return()")
            self.emit("endif()")
        # Only an active variant can require its body inputs.
        guard_inputs = self.inputs.copy()
        body_start = len(self.lines)
        self.statements(self.body)
        self.lines[body_start:body_start] = checks(
            {
                name: kind
                for name, kind in self.inputs.items()
                if name not in guard_inputs
            }
        )
        self.lines[:0] = checks(guard_inputs)
        self.emit("set(${output_prefix}_enabled true PARENT_SCOPE)")
        # Export the header-writer contract, not GN build metadata.
        self.exports = self.locals & {
            "args",
            "defines",
            "header",
            "header_dir",
            "outputs",
            "script",
        }
        for name in sorted(self.exports):
            value = self.values[name]
            self.emit(f"set(${{output_prefix}}_{name} {value.reference} PARENT_SCOPE)")
        return self.lines


def find_target(tree, name: str, guards=()):
    results = []
    for node in tree.get("child", []):
        if node["type"] == "FUNCTION":
            children = node.get("child", [])
            if (
                node["value"]
                in (
                    "buildconfig_header",
                    "source_set",
                    "static_library",
                    "group",
                    "config",
                    "action",
                )
                and len(children) == 2
                and children[0].get("child")
            ):
                argument = children[0]["child"][0]
                if argument["type"] == "LITERAL" and argument["value"] == json.dumps(
                    name
                ):
                    results.append((node, guards))
        elif node["type"] == "CONDITION":
            condition, then, *otherwise = node["child"]
            results.extend(find_target(then, name, (*guards, (condition, True))))
            if otherwise:
                branch = otherwise[0]
                if branch["type"] == "CONDITION":
                    branch = {"child": [branch]}
                results.extend(find_target(branch, name, (*guards, (condition, False))))
    return results


def checks(inputs: dict[str, str]) -> list[str]:
    lines = []
    for kind in sorted(set(inputs.values())):
        names = [quote(name) for name in sorted(inputs) if inputs[name] == kind]
        lines.extend(
            "  " + line
            for line in format_call(
                "_managed_component_check_inputs", [quote(kind), *names]
            )
        )
    return lines
