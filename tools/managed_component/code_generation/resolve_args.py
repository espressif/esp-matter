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

"""Slice and compile upstream argument declarations and normalization steps.

The slice follows data dependencies, not a feature-name allowlist. GN metadata
locates declaration owners; original AST expressions determine all values.
"""

from __future__ import annotations

from dataclasses import dataclass
import hashlib
import json
from pathlib import Path

from utils.cmake import format_call, quote
from utils.execution import CodegenError, run

from .gn_profile import UNKNOWN, evaluate, specialize
from .gn_compiler import (
    Compiler,
    Value,
    assigned_names,
    input_type,
    references,
    string_parts,
    walk,
)


def module_tree(node):
    if "child" not in node:
        return node
    children = [
        module_tree(child)
        for child in node["child"]
        if not (
            node["type"] == "BLOCK"
            and child["type"] == "FUNCTION"
            and child["value"]
            not in (
                "declare_args",
                "assert",
                "import",
                "foreach",
            )
        )
    ]
    return {**node, "child": children}


def sliced(node, names: set[str], *, assertions: bool = True):
    kind = node["type"]
    if kind == "BINARY":
        return node if assigned_names(node) & names else None
    if kind == "CONDITION":
        condition, then, *otherwise = node["child"]
        then = sliced(then, names, assertions=assertions)
        other = (
            sliced(otherwise[0], names, assertions=assertions) if otherwise else None
        )
        if then is None and other is None:
            return None
        result = dict(node)
        result["child"] = [condition, then or {"type": "BLOCK", "child": []}]
        if other is not None:
            result["child"].append(other)
        return result
    if kind == "FUNCTION":
        if node["value"] == "declare_args":
            body = sliced(node["child"][1], names, assertions=assertions)
            if body:
                result = dict(node)
                result["child"] = [node["child"][0], body]
                return result
        elif (
            node["value"] == "assert"
            and assertions
            and references(node["child"][0]["child"][0]) & names
        ):
            return node
        return None
    if kind == "BLOCK":
        children = [
            result
            for child in node.get("child", [])
            if (result := sliced(child, names, assertions=assertions)) is not None
        ]
        if children:
            return {**node, "child": children}
    return None


def live_slice(node, names):
    """Keep the requested bindings and their transitive reads."""
    names = set(names)
    while True:
        selected = sliced(node, names) or {"type": "BLOCK", "child": []}
        additions = references(selected) - names
        if not additions:
            return selected
        names |= additions


def target_scope(tree, target, names):
    """Select live file normalization, excluding argument defaults."""
    line = target["location"]["begin_line"]
    prefix = {
        "type": "BLOCK",
        "child": [
            node
            for node in tree.get("child", [])
            if node["location"]["begin_line"] < line
            and node["location"]["end_line"] < line
        ],
    }

    def normalization(node):
        if node["type"] == "FUNCTION" and node["value"] == "declare_args":
            return {"type": "BLOCK", "child": []}
        return (
            {**node, "child": [normalization(child) for child in node["child"]]}
            if "child" in node
            else node
        )

    return live_slice(normalization(module_tree(prefix)), names)


def target_body(tree, target):
    body = target["child"][1]
    scope = target_scope(tree, target, references(body))
    return {**body, "child": scope["child"] + body["child"]}


@dataclass(frozen=True)
class Step:
    path: str
    index: int
    node: dict


class ScopeCompiler(Compiler):
    def __init__(self, path: str, body, symbols: dict[str, Value]):
        super().__init__("argument resolution", path, body, (), {})
        self.values = symbols.copy()

    def declare_args(self, node):
        body = node["child"][1]
        declared = sorted(assigned_names(body))
        previous = self.values.copy()
        for name in declared:
            self.values[name] = Value(f"_mc_default_{name}", previous[name].kind)
        arguments = [quote(name) for name in declared]
        for line in format_call("_managed_component_begin_defaults", arguments):
            self.emit(line)
        self.statements(body)
        # GN applies overrides only after evaluating the entire defaults block.
        for line in format_call("_managed_component_finish_defaults", arguments):
            self.emit(line)
        self.values = previous

    def identifier(self, node):
        name = node["value"]
        if name not in self.values:
            self.fail(node, f"Unresolved imported binding: {name}")
        value = self.values[name]
        self.emit(
            f"_managed_component_require_defined({quote(value.variable)} "
            f"{quote(self.path + ': undefined GN binding ' + name)})"
        )
        return value


class ArgumentResolver:
    def __init__(
        self,
        root: Path,
        build: Path,
        gn: str,
        arguments: dict,
        constants: dict | None = None,
    ):
        self.constants = constants or {}
        self.root, self.build, self.gn = root, build, gn
        self.arguments = arguments
        self.trees = {}
        self.steps = {}
        self.owners = {}
        self.needed = set()
        self.context = {}
        self.types = {
            name: input_type(data["default"]["value"])
            for name, data in arguments.items()
            if not data["default"]["value"].startswith("{")
        }
        self.import_roots = {}
        for name, data in arguments.items():
            value = data.get("current", data["default"])["value"]
            if value.startswith('"'):
                parts = string_parts(value)
                if all(kind == "text" for kind, _ in parts):
                    self.import_roots[name] = "".join(text for _, text in parts)
        self.implicit = {
            name: data["default"]["value"]
            for name, data in arguments.items()
            if "file" not in data["default"]
        }
        for data in arguments.values():
            if "file" in data["default"]:
                self.load(data["default"]["file"])
        for path, tree in list(self.trees.items()):
            for index, node in enumerate(tree.get("child", [])):
                if node["type"] == "FUNCTION" and node["value"] not in (
                    "declare_args",
                    "assert",
                ):
                    continue
                names = assigned_names(node)
                if names or (node["type"] == "FUNCTION" and node["value"] == "assert"):
                    step = Step(path, index, node)
                    self.steps[(path, index)] = step
                    for name in names:
                        self.owners.setdefault(name, set()).add(path)

    def proven_constants(self):
        """Project unambiguous, unconditional imported aliases into target scopes."""
        writes = {}
        for step in self.steps.values():
            for name in assigned_names(step.node):
                if name not in self.arguments:
                    writes.setdefault(name, []).append(step.node)
        values = self.constants.copy()
        pending = {
            name: nodes[0]
            for name, nodes in writes.items()
            if len(nodes) == 1
            and nodes[0]["type"] == "BINARY"
            and nodes[0]["value"] == "="
            and nodes[0]["child"][0].get("value") == name
        }
        while pending:
            resolved = {}
            for name, node in pending.items():
                value = evaluate(node["child"][1], values)
                if value is not UNKNOWN:
                    resolved[name] = value
            if not resolved:
                break
            values.update(resolved)
            for name in resolved:
                del pending[name]
        return values

    def load(self, path: str):
        if path in self.trees:
            return
        source = self.root / path[2:] if path.startswith("//") else Path(path)
        if not source.is_absolute():
            raise CodegenError(
                f"Argument declaration has a relative source path: {path}"
            )
        if not source.is_file():
            raise CodegenError(f"Missing imported source: {path}")
        tree = specialize(
            json.loads(run([self.gn, "format", "--dump-tree=json", str(source)])),
            self.constants,
        )
        tree = module_tree(tree)
        self.trees[path] = tree
        for item in tree.get("child", []):
            if item["type"] == "FUNCTION" and item["value"] == "import":
                literal = item["child"][0]["child"][0]
                parts = string_parts(literal["value"])
                if any(
                    kind == "variable" and name not in self.import_roots
                    for kind, name in parts
                ):
                    # A selected unresolved binding will fail below; unrelated
                    # build templates need not be evaluated by this slice.
                    continue
                imported = "".join(
                    text if kind == "text" else self.import_roots[text]
                    for kind, text in parts
                )
                if not imported.startswith("//"):
                    imported = (
                        str(Path(path).parent / imported)
                        if not path.startswith("//")
                        else "//" + str(Path(path[2:]).parent / imported)
                    )
                self.load(imported)

    def owner(self, name: str) -> str:
        if name in self.arguments and "file" in self.arguments[name]["default"]:
            return self.arguments[name]["default"]["file"]
        paths = self.owners.get(name, set())
        if not paths and name in self.implicit:
            return "@builtin"
        if len(paths) != 1:
            raise CodegenError(
                f"Expected one imported binding owner for {name}, found {sorted(paths)}"
            )
        return next(iter(paths))

    def infer(self, node) -> str:
        kind = node["type"]
        if kind == "IDENTIFIER":
            if node["value"] not in self.types:
                raise CodegenError(
                    f"Type of imported binding is unresolved: {node['value']}"
                )
            return self.types[node["value"]]
        if kind == "LIST":
            return "list"
        if kind == "LITERAL":
            return input_type(node["value"])
        if kind == "UNARY":
            return "bool" if node["value"] == "!" else "int"
        if kind == "BINARY":
            if node["value"] in ("==", "!=", "&&", "||", ">", "<", ">=", "<="):
                return "bool"
            return self.infer(node["child"][0])
        raise CodegenError(
            f"Unsupported binding type expression: {kind} {node.get('value', '')}"
        )

    def plan(self, names: set[str], context: dict[str, str]):
        self.context = context
        self.types.update({name: "string" for name in context})
        self.needed = names.copy()
        while True:
            additions = set()
            selected = {}
            for name in self.needed - set(context):
                path = self.owner(name)
                for key, step in self.steps.items():
                    if step.path != path:
                        continue
                    part = sliced(step.node, self.needed)
                    if part is not None:
                        selected[key] = (step, part)
                        additions |= references(part)
            additions -= self.needed
            if not additions:
                break
            self.needed |= additions
        for name in self.needed & set(self.arguments) - set(self.types):
            raise CodegenError(f"Unsupported selected GN argument type: {name}")
        missing = sorted(self.needed - set(self.types))
        while missing:
            remaining = []
            errors = {}
            for name in missing:
                path = self.owner(name)
                assignments = [
                    item
                    for step, part in selected.values()
                    if step.path == path
                    for item in walk(part)
                    if item["type"] == "BINARY"
                    and item["value"] == "="
                    and item["child"][0].get("value") == name
                ]
                try:
                    kinds = {self.infer(item["child"][1]) for item in assignments}
                except CodegenError as error:
                    remaining.append(name)
                    errors[name] = str(error)
                    continue
                if len(kinds) != 1:
                    raise CodegenError(
                        f"Inconsistent imported binding type: {name}: {kinds}"
                    )
                self.types[name] = kinds.pop()
            if remaining == missing:
                raise CodegenError(f"Unresolved imported types: {errors}")
            missing = remaining
        providers = {}
        for key, (step, part) in selected.items():
            for name in assigned_names(part):
                if step.path == self.owner(name):
                    providers.setdefault(name, []).append(key)
        for entries in providers.values():
            entries.sort(key=lambda key: key[1])
        order = []
        visiting = set()
        visited = set()

        def visit(key):
            if key in visited:
                return
            if key in visiting:
                raise CodegenError(f"Cyclic argument dependency at {key}")
            visiting.add(key)
            step, part = selected[key]
            reads = references(part)
            declared = set().union(
                *(
                    assigned_names(item["child"][1])
                    for item in walk(part)
                    if item["type"] == "FUNCTION" and item["value"] == "declare_args"
                )
            )
            for name in sorted(reads - declared - set(context)):
                choices = providers.get(name, [])
                earlier = [
                    candidate
                    for candidate in choices
                    if candidate[0] == step.path and candidate[1] < step.index
                ]
                dependency = (
                    earlier[-1] if earlier else (choices[-1] if choices else None)
                )
                if dependency is None or (dependency == key and name in self.implicit):
                    if name in self.implicit:
                        continue
                    raise CodegenError(
                        f"No declaration/normalization for {name} used by {step.path}"
                    )
                visit(dependency)
            # Mutations of a binding depend on that binding's previous step,
            # even when the RHS does not mention it.
            for name in sorted(assigned_names(part)):
                earlier = [
                    candidate
                    for candidate in providers.get(name, [])
                    if candidate[0] == step.path and candidate[1] < step.index
                ]
                if earlier:
                    visit(earlier[-1])
            visiting.remove(key)
            visited.add(key)
            order.append(key)

        for key in sorted(selected):
            visit(key)
        return [(selected[key][0], selected[key][1]) for key in order]

    def profile(self):
        tree = json.loads(
            run([self.gn, "format", "--dump-tree=json", str(self.root / ".gn")])
        )
        scope = next(
            (
                node["child"][1]
                for node in tree.get("child", [])
                if node["type"] == "BINARY"
                and node["child"][0].get("value") == "default_args"
            ),
            {"type": "BLOCK", "child": []},
        )

        def expand(block, owner: str):
            children = []
            for node in block.get("child", []):
                if node["type"] == "FUNCTION" and node["value"] == "import":
                    literal = node["child"][0]["child"][0]["value"]
                    parts = string_parts(literal)
                    missing = {
                        text
                        for kind, text in parts
                        if kind == "variable" and text not in self.import_roots
                    }
                    if missing:
                        raise CodegenError(
                            f"Unresolved default-profile import: {literal}: {sorted(missing)}"
                        )
                    path = "".join(
                        text if kind == "text" else self.import_roots[text]
                        for kind, text in parts
                    )
                    if not path.startswith("//"):
                        path = "//" + str(Path(owner[2:]).parent / path)
                    self.load(path)
                    children.extend(expand(self.trees[path], path)["child"])
                elif not (
                    node["type"] == "FUNCTION" and node["value"] == "declare_args"
                ):
                    children.append(node)
            return {"type": "BLOCK", "child": children}

        return sliced(expand(scope, "//.gn"), self.needed, assertions=False)

    def compile(self, names: set[str], context: dict[str, str], *, platform_modules):
        steps = self.plan(names, context)
        globals_ = {
            name: Value(f"_mc_resolved_{name}", self.types[name])
            for name in self.needed
        }
        arguments = self.needed & set(self.arguments)
        groups = {
            kind: sorted(name for name in arguments if self.types[name] == kind)
            for kind in sorted({self.types[name] for name in arguments})
        }
        lines = []

        def emit_call(name, values):
            lines.extend("  " + line for line in format_call(name, values))

        for kind, names in groups.items():
            variable = f"_mc_arguments_{kind}"
            emit_call("set", [variable, *(quote(name) for name in names)])
            lines += [
                f"  foreach(_mc_argument IN LISTS {variable})",
                f'    _managed_component_check_override("${{_mc_argument}}" {quote(kind)})',
                "  endforeach()",
            ]
        emit_call(
            "set", ["_mc_arguments", *(f"${{_mc_arguments_{kind}}}" for kind in groups)]
        )
        for name, value in sorted(context.items()):
            if name in self.needed:
                lines.append(f"  set(_mc_resolved_{name} {quote(value)})")
        profile = self.profile()
        profile_names = assigned_names(profile) if profile else set()
        if profile:
            symbols = {
                name: Value(f"_mc_override_{name}", self.types[name])
                for name in profile_names
            }
            compiler = ScopeCompiler("//.gn default_args", profile, symbols)
            compiler.statements(profile)
            lines.extend(compiler.lines)
        lines += [
            "  foreach(_mc_argument IN LISTS _mc_arguments)",
            '    _managed_component_capture_override("${_mc_argument}")',
            "  endforeach()",
        ]
        for name in sorted(self.needed & set(self.implicit)):
            literal = self.implicit[name]
            if literal.startswith('"'):
                literal = "".join(text for _, text in string_parts(literal))
            lines += [
                f"  if(DEFINED _mc_override_{name})",
                f'  set(_mc_resolved_{name} "${{_mc_override_{name}}}")',
                "  else()",
                f"  set(_mc_resolved_{name} {quote(literal)})",
                "  endif()",
            ]
        for step, part in steps:
            block = {"type": "BLOCK", "child": [part]}
            compiler = ScopeCompiler(step.path, block, globals_)
            compiler.statements(block)
            platform = platform_modules.get(step.path)
            if platform:
                lines.append(
                    f'  if("${{_mc_resolved_chip_device_platform}}" STREQUAL {quote(platform)})'
                )
            lines.extend(compiler.lines)
            if platform:
                lines.append("  endif()")
        lines += [
            "  foreach(_mc_argument IN LISTS _mc_arguments)",
            # A declare_args block may be inactive. Active consumers still validate
            # every binding they read, including the guards themselves.
            "    if(DEFINED _mc_resolved_${_mc_argument})",
            '      _managed_component_export_argument("${_mc_argument}")',
            "    endif()",
            "  endforeach()",
        ]
        for name in sorted(self.needed - arguments):
            lines.append(f"  _managed_component_export_argument({quote(name)})")
        sources = {
            path: hashlib.sha256(
                (
                    self.root / path[2:] if path.startswith("//") else Path(path)
                ).read_bytes()
            ).hexdigest()
            for path in {step.path for step, _ in steps}
        }
        return lines, {name: self.types[name] for name in sorted(self.needed)}, sources
