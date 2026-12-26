# Harbor Xcode builds

Open `tools/xcode/Harbor.xcodeproj` on a Mac with full Xcode, its iOS SDK and Python 3.9 or newer. The simulator package targets Apple silicon. Select one shared scheme and choose **Product → Build**. These build-only external targets delegate compilation to SCons and linking and packaging to the repository scripts. The schemes have no Run or Archive action. The unsigned device builds require signing before installation.

## Setup

From the repository root, install the same Python dependencies used by the build workflow. Xcode's launcher prepends this virtual environment to the build scripts' search path.

```sh
xcodebuild -version
python3 -m venv tools/xcode/.venv
tools/xcode/.venv/bin/python3 -m pip install scons==4.11.1 zstandard
xcodebuild -list -project tools/xcode/Harbor.xcodeproj
```

The first build downloads and verifies the pinned engine and patch archives unless both are already in `.work`. Run one target at a time. Each build replaces the shared `out/Harbor.app`, `out/Harbor.dSYM.zip` and dependency list. Keep symbols together with their matching package.

| Scheme | Script argument | Package |
| --- | --- | --- |
| Harbor Device | `device` | `out/Harbor-device.ipa` |
| Harbor Simulator | `simulator` | `out/Simulator.zip` and locally signed simulator app |
| Harbor Debug | `debug` | `out/Harbor-debug.ipa` |

The target selects the build variant. Changing the Xcode configuration alone leaves that variant unchanged. Debug uses the device SDK, disables engine optimization and skips the final strip step. Symbol detail follows `scripts/engine.sh`.

## Command line

```sh
project=tools/xcode/Harbor.xcodeproj
xcodebuild -project "$project" -target 'Harbor Device' -configuration Release build
xcodebuild -project "$project" -target 'Harbor Simulator' -configuration Debug build
xcodebuild -project "$project" -target 'Harbor Debug' -configuration Debug build
```

The launcher calls `bash scripts/fetch.sh`, `bash scripts/engine.sh <variant>` and `bash scripts/package.sh <variant>` from the repository root. Xcode builds share a file lock and reuse the patched source until the engine revision, fetch script, patch inputs or injected native files change. Do not use direct shell builds in parallel with Xcode in the same checkout. Edit the patch sources to preserve changes when Godot is re-extracted.

Set `HARBOR_REFRESH=1` on the xcodebuild command line to force a fresh extraction. The fetch script moves the previous tree under `.work/previous-*`. Review these backups periodically for disk usage. Set `JOBS=2` to reduce concurrent SCons compiler jobs.

## Reproduce and check the project

Edit `generate.py` to change the generated project or shared schemes. The generator uses only the Python standard library.

```sh
python3 tools/xcode/generate.py
python3 tools/xcode/generate.py --check
python3 tools/xcode/test_project.py -v
```

The offline tests check the generated files, target references, SDK settings, stage dispatch, cache refresh and failure propagation with fixture scripts. They run `plutil` when available. Confirm target discovery with `xcodebuild -list` on macOS and perform the real builds separately.
