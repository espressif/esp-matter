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

"""Specialize source-proven profile bindings and propagate constants through GN."""

import json
import re
from dataclasses import dataclass
from itertools import product

from utils.cmake import cmake_arguments, cmake_statements, parse_cmake
from utils.execution import CodegenError

from .gn_compiler import assigned_names, string_parts

UNKNOWN = object()


@dataclass(frozen=True)
class Variants:
    values: tuple


def alternatives(value):
    return value.values if isinstance(value, Variants) else (value,)


def merge(values):
    unique = []
    for value in values:
        if value is UNKNOWN:
            return UNKNOWN
        for candidate in alternatives(value):
            if not any(
                type(candidate) is type(old) and candidate == old for old in unique
            ):
                unique.append(candidate)
    return unique[0] if len(unique) == 1 else Variants(tuple(unique))


def bridge_argument_writes(bridge):
    """Read the supported SDK macro contract, never infer immutability from regex misses."""
    tree = parse_cmake(bridge)
    writers = set()
    helpers = set()

    def inspect(node):
        for block in getattr(node, "blocks", []):
            declaration = cmake_arguments(block.open_stmt)
            if (
                block.open_stmt.get_funname() == "macro"
                and declaration
                and declaration[0].lower() in {"chip_gn_arg_append", "chip_gn_arg_bool"}
            ):
                if len(declaration) != 3:
                    raise CodegenError("Unsupported SDK GN argument macro parameters")
                name, key, value = declaration
                helpers.add(name.lower())
                for command in cmake_statements(block.body):
                    args = cmake_arguments(command)
                    if command.get_funname() in {"if", "elseif", "else", "endif"}:
                        continue
                    if (
                        command.get_funname() != "string"
                        or args[:2] != ["APPEND", "chip_gn_args"]
                        or len(args) != 3
                    ):
                        raise CodegenError("Unsupported SDK GN argument macro body")
                    try:
                        assignment = json.loads(args[2])
                    except json.JSONDecodeError as error:
                        raise CodegenError(
                            "Unsupported SDK GN argument assignment"
                        ) from error
                    values = (
                        [f"${{{value}}}"]
                        if name.lower().endswith("append")
                        else ["true", "false"]
                    )
                    if not any(
                        re.fullmatch(
                            re.escape(f"${{{key}}}")
                            + r"\s*=\s*"
                            + re.escape(item)
                            + r"\n",
                            assignment,
                        )
                        for item in values
                    ):
                        raise CodegenError(
                            "SDK GN macro must write only its named argument"
                        )
                    writers.add(command)
        for child in getattr(node, "children", []):
            inspect(child)

    inspect(tree)
    result = {}
    for command in cmake_statements(tree):
        name, args = command.get_funname(), cmake_arguments(command)
        if (
            name in {"set", "unset"} and args and "$" in args[0]
        ) or name == "cmake_language":
            raise CodegenError(
                "Dynamic SDK CMake writes prevent safe profile specialization"
            )
        if name.startswith("chip_gn_arg_"):
            if name not in helpers or len(args) != 2:
                raise CodegenError("Unsupported SDK GN argument call")
            try:
                key = json.loads(args[0]) if args[0].startswith('"') else args[0]
            except json.JSONDecodeError as error:
                raise CodegenError("Invalid SDK GN argument name") from error
            if not isinstance(key, str) or not re.fullmatch(r"[A-Za-z_]\w*", key):
                raise CodegenError(
                    "Dynamic SDK GN argument names prevent safe profile specialization"
                )
            result.setdefault(key, []).append(
                (name.removeprefix("chip_gn_arg_"), args[1])
            )
        elif (
            any(
                arg in {"chip_gn_args", '"chip_gn_args"'}
                or (arg.startswith("[") and "chip_gn_args" in arg)
                for arg in args
            )
            and command not in writers
        ):
            # Static imports carry no argument assignments. Other mutations need
            # an explicit bridge contract before any profile can be specialized.
            value = (
                args[1]
                if name == "set" and args[:1] == ["chip_gn_args"] and len(args) == 2
                else (
                    args[2]
                    if name == "string"
                    and args[:2] == ["APPEND", "chip_gn_args"]
                    and len(args) == 3
                    else ""
                )
            )
            try:
                content = json.loads(value)
            except json.JSONDecodeError:
                content = ""
            if not isinstance(content, str) or not re.fullmatch(
                r'import\("//[^"$\r\n]+"\)\n', content
            ):
                raise CodegenError("Unrecognized write/access to SDK chip_gn_args")
    return result


def profile_domains(arguments, writes):
    result = {}
    for name, calls in sorted(writes.items()):
        current = arguments.get(name, {}).get("current", {})
        if current.get("file") not in ("//.gn", "//args.gni"):
            continue
        try:
            base = json.loads(current["value"])
            values = [
                json.loads(json.loads(value))
                for kind, value in calls
                if kind == "append" and "$" not in value
            ]
        except (json.JSONDecodeError, TypeError):
            continue
        if (
            not isinstance(base, str)
            or len(values) != len(calls)
            or any(not isinstance(value, str) for value in values)
        ):
            continue
        result[name] = sorted(set([base, *values]))
    return result


def profile_constants(arguments, writes):
    constants = {}
    for name, argument in arguments.items():
        current = argument.get("current", {})
        if name in writes or current.get("file") not in ("//.gn", "//args.gni"):
            continue
        try:
            value = json.loads(current["value"])
        except json.JSONDecodeError:
            continue
        if isinstance(value, (str, bool, int)):
            constants[name] = value
    return constants


def evaluate(node, constants):
    kind = node["type"]
    if kind == "IDENTIFIER":
        return constants.get(node["value"], UNKNOWN)
    if kind == "LITERAL":
        if node["value"].startswith('"'):
            try:
                segments = string_parts(node["value"])
            except CodegenError:
                # Namespace interpolation is not a scalar constant; required
                # expressions still go through the compiler's normal checks.
                return UNKNOWN
            parts = []
            for kind, text in segments:
                value = text if kind == "text" else constants.get(text, UNKNOWN)
                if value is UNKNOWN or not isinstance(value, (str, bool, int)):
                    return UNKNOWN
                parts.append(
                    str(value).lower() if isinstance(value, bool) else str(value)
                )
            return "".join(parts)
        return json.loads(node["value"])
    if kind == "UNARY":
        value = evaluate(node["child"][0], constants)
        if node["value"] == "!" and isinstance(value, bool):
            return not value
        if node["value"] == "-" and type(value) is int:
            return -value
    if kind == "BINARY":
        operator = node["value"]
        left = evaluate(node["child"][0], constants)
        if operator == "&&" and left is False:
            return False
        if operator == "||" and left is True:
            return True
        right = evaluate(node["child"][1], constants)
        if isinstance(left, Variants) or isinstance(right, Variants):
            results = []
            for first, second in product(alternatives(left), alternatives(right)):
                comparison = {
                    **node,
                    "child": [
                        {"type": "IDENTIFIER", "value": "left"},
                        {"type": "IDENTIFIER", "value": "right"},
                    ],
                }
                results.append(evaluate(comparison, {"left": first, "right": second}))
            return merge(results)
        if left is UNKNOWN or right is UNKNOWN or type(left) is not type(right):
            return UNKNOWN
        if operator == "==":
            return left == right
        if operator == "!=":
            return left != right
        if operator == "&&" and isinstance(left, bool):
            return left and right
        if operator == "||" and isinstance(left, bool):
            return left or right
        if operator == "+" and isinstance(left, str):
            return left + right
        if type(left) is int:
            if operator == ">":
                return left > right
            if operator == "<":
                return left < right
            if operator == ">=":
                return left >= right
            if operator == "<=":
                return left <= right
    return UNKNOWN


def expression(node, constants):
    value = evaluate(node, constants)
    if (
        value is not UNKNOWN
        and not isinstance(value, Variants)
        and not (isinstance(value, str) and "$" in value)
    ):
        return {**node, "type": "LITERAL", "value": json.dumps(value), "child": []}
    if "child" not in node:
        return node
    return {**node, "child": [expression(child, constants) for child in node["child"]]}


def specialize(node, constants):
    """Forward abstract interpretation; unknown control flow merges both states.

    declare_args defaults are not constants: overrides commit after the entire
    block. Only publisher-profile bindings survive that boundary as constants.
    Target-local writes shadow inherited profile arguments.
    """
    fixed = constants.copy()

    def transform(item, state):
        kind = item["type"]
        if kind == "BLOCK":
            children = []
            for child in item.get("child", []):
                result = transform(child, state)
                if child["type"] == "CONDITION" and result["type"] == "BLOCK":
                    children.extend(result.get("child", []))
                else:
                    children.append(result)
            return {**item, "child": children}
        if kind == "CONDITION":
            condition, then, *otherwise = item["child"]
            value = evaluate(condition, state)
            empty = {"type": "BLOCK", "child": []}
            other = otherwise[0] if otherwise else empty
            if isinstance(value, bool):
                return transform(then if value else other, state)
            before = state.copy()
            left, right = before.copy(), before.copy()
            then = transform(then, left)
            other = transform(other, right)
            state.clear()
            state.update(
                {
                    name: merge([value, right[name]])
                    for name, value in left.items()
                    if name in right
                }
            )
            children = [expression(condition, before), then]
            if otherwise:
                children.append(other)
            return {**item, "child": children}
        if kind == "BINARY" and item["value"] in ("=", "+=", "-="):
            destination, rhs = item["child"]
            rhs = expression(rhs, state)
            name = destination.get("value")
            value = evaluate(rhs, state) if item["value"] == "=" else UNKNOWN
            if value is UNKNOWN:
                state.pop(name, None)
            else:
                state[name] = value
            return {**item, "child": [destination, rhs]}
        if kind == "FUNCTION" and item["value"] == "declare_args":
            arguments, body = item["child"]
            defaults = state.copy()
            body = transform(body, defaults)
            for name in assigned_names(item["child"][1]):
                state.pop(name, None)
                if name in fixed:
                    state[name] = fixed[name]
            return {**item, "child": [arguments, body]}
        if kind == "FUNCTION" and item["value"] == "foreach":
            arguments, body = item["child"]
            iterator = arguments["child"][0]["value"]
            written = assigned_names(body) | {iterator}
            local = {
                name: value for name, value in state.items() if name not in written
            }
            body = transform(body, local)
            for name in written:
                state.pop(name, None)
            return {**item, "child": [arguments, body]}
        if kind == "FUNCTION" and item["value"] == "template":
            return item
        if (
            kind == "FUNCTION"
            and len(item.get("child", [])) == 2
            and item["child"][1]["type"] == "BLOCK"
        ):
            arguments, body = item["child"]
            local = {
                name: value
                for name, value in state.items()
                if name not in assigned_names(body)
            }
            return {**item, "child": [arguments, transform(body, local)]}
        if kind == "FUNCTION" and item["value"] == "assert":
            return {
                **item,
                "child": [expression(child, state) for child in item["child"]],
            }
        return item

    return transform(node, constants.copy())
