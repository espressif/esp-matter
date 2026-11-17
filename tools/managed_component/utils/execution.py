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

"""Publisher subprocess execution and failure reporting."""

from __future__ import annotations

from pathlib import Path
import subprocess


class CodegenError(Exception):
    """An input cannot be translated without changing its semantics."""


def run(
    command: list[str], *, cwd: Path | None = None, env: dict[str, str] | None = None
) -> str:
    try:
        result = subprocess.run(
            command,
            cwd=cwd,
            env=env,
            check=True,
            capture_output=True,
            text=True,
            timeout=120,
        )
    except (subprocess.CalledProcessError, subprocess.TimeoutExpired, OSError) as error:
        detail = "\n".join(
            stream.decode(errors="replace") if isinstance(stream, bytes) else stream
            for stream in (getattr(error, "stdout", ""), getattr(error, "stderr", ""))
            if stream
        ) or str(error)
        raise CodegenError(f"{command[0]} failed: {detail}") from error
    return result.stdout
