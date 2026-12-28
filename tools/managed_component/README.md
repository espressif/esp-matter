# ESP-Matter managed component pipeline

## Usage

Run from the repository root with the CHIP submodule initialized and the
ESP-IDF and CHIP environments active. Use a new or empty directory on disk,
not `tmpfs`.

```sh
python -m pip install -r tools/managed_component/requirements.txt
python tools/managed_component/pipeline.py --work-dir /path/on/disk/candidate
```

The default run builds and compares all cases in `inputs/validation.yml`.
It does not upload to the Component Registry.

| Option | Effect |
| --- | --- |
| `--case light_wifi` | Select one application. Repeat to select more. |
| `--headers-only` | Check headers and source selection without packaging. |
| `--skip-builds` | Pack and verify the archive without building applications. |
| `--jobs N` | Limit parallel build jobs. |
| `--keep-builds` | Keep successful builds for inspection. |
| `--repository PATH` | Use another initialized SDK checkout and its inputs. |
| `--matrix PATH` | Override the validation matrix. |

Workspace outputs:

- `report.json` contains the status, log paths, comparison results, and RAM and
  flash sizes. Each `delta` is the managed size minus the native size in bytes.
- `package-source/` contains the complete staged component.
- `dist/` contains the component archive.

Run unit tests separately:

```sh
python -m unittest discover -s tools/managed_component/tests -v
```

## Architecture

| Directory | Responsibility |
| --- | --- |
| `inputs/` | SDK-specific source selection, package contents, dependencies, release metadata, and validation cases. |
| `code_generation/` and `templates/` | Translate CHIP GN rules and native SDK declarations into CMake. |
| `publication/` | Stage the component, generate `idf_component.yml`, pack the archive, and verify its contents. |
| `validation/` | Compare GN and CMake outputs, then build each example against upstream CHIP and the extracted component. Check build arguments, generated headers, and strong ELF symbols. |
| `artifacts/` | Provide the CMake files and Python scripts that select sources and generate headers in ESP-IDF builds without GN or Pigweed. |

Edit `inputs/` and the generator, not the generated root `CMakeLists.txt`,
manifest, or artifacts. See [AGENTS.md](AGENTS.md) for maintenance rules.

List GN modules in `inputs/sources.yml`, including header-only modules that
export include paths. Within this scope, the generator follows literal GN
dependencies and public configs. It applies include paths to the consuming
sources under their GN conditions and scans the union for packaging. Keep
SDK-wide and bridge-provided search roots in `inputs/payload.yml`.

External platforms supply their own sources and device header through
`external_platform.cmake`. See [the ESP32 example](../../examples/common/external_platform/external_platform.cmake).
