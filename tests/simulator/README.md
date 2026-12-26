# Harbor editor acceptance test

Run from the repository root after packaging the Simulator build. This requires Xcode, a compatible iOS Simulator runtime and the iPad (10th generation) device type.

```sh
bash tests/simulator/run.sh out/Harbor.app out/simulator-results
```

The Python 3 runner creates and removes a disposable iPad, using the newest available iOS runtime. It expects an empty results directory. The boot and scenario budget is six minutes. Allow extra time for device creation, diagnostics and cleanup.

For a baseline on the official desktop Godot 4.7.2 editor, pass the executable path.

```sh
bash tests/simulator/run.sh --desktop /path/to/godot out/desktop-results
```

## What the test does

1. Launch the Project Manager and verify Godot recorded the completion of Project Manager construction and startup in `manager.json`. On the Simulator check the process is still live and capture `manager.png`.
2. Launch the editor with a fresh copy of `Probe`. Only copies containing the runner's `.checks/enabled` marker activate the automation. The editor plugin creates a scene with a Node2D root, adds an owned Sprite2D with a generated gradient, saves through EditorInterface and closes it. Reopening must yield a different root object with the saved sprite and texture. Capture `editor.png`.
3. Set and save the main scene. Exercise Play Project, Play Current Scene and Play Custom Scene with the saved level. Each run must produce its own evidence file from a GDScript physics callback. A CharacterBody2D must fall over 80 pixels and land on a StaticBody2D while outside editor mode. Capture `play.png` after landing on the first run.
4. Stop after each landing. On iOS the game must run in the editor process with a separate SceneTree, and the tree's instance ID must become invalid after Stop. Each return must preserve the editor's scene root and the original sprite position. Capture `stopped.png` after the third return.

## Evidence and limits

A successful run writes `summary.json`, `Playground.tscn`, engine logs and the three game reports `main.json`, `current.json` and `custom.json`. Simulator captures use `simctl io` while the editor waits for the host. Inspect them visually for rendering problems, occlusion and layout. On failure the runner exits nonzero and retains available logs, progress JSON and a best-effort failure screenshot.

The probe invokes the editor API directly. It does not exercise touch hit testing, navigation from Project Manager to editor or physical hardware. All Play variants target the same scene. The desktop baseline uses separate child processes and skips screenshots. Its results cannot validate Harbor's in-process implementation. Engine allocation samples after each stop are diagnostic snapshots and cannot establish a leak rate or total process memory.
