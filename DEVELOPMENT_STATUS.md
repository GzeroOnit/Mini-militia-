# Harbor development status

Current gate is Phase 1, launch of the actual editor on iPadOS. Later features in source still require platform testing.

* [4.8 baseline](https://github.com/GzeroOnit/Mini-militia-/actions/runs/51775398804) compiled both editor libraries. The in-process lifecycle patches failed to apply to that version. Switched to 4.7.2.
* [First packaged build attempt](https://github.com/GzeroOnit/Mini-militia-/actions/runs/51798304549) expired in the macOS ARM runner queue.
* [Retry](https://github.com/GzeroOnit/Mini-militia-/actions/runs/51964780461) uses Intel Macs to cross-compile arm64 device and debug applications. Simulator uses an ARM Mac.
* Linux official 4.7.2 passed 45 project checks and 20 desktop editor probe checks. See tests/projects and tests/simulator. These use the desktop process model. The seven changed editor and runtime C++ units also passed syntax checks against generated Linux headers with IOS_ENABLED. UIKit requires Xcode.
* No physical device results. No benchmarks. The 30 and 60 FPS values are targets. Economy, Balanced and Performance use 50%, 80% and 100% of the editor 3D resolution scale and cap preview entries at 64, 160 and 320. The editor cap is left alone during play.

Next inspect build diagnostics and validate the device IPA and symbols. Verify project manager, save/reopen, game tree isolation and teardown in the simulator. Inspect captures. Test signing, repeated Stop, backgrounding, audio, controllers, Pencil, keyboard occlusion, external files and memory pressure on iPad13,18. Virtual mouse, full debugger support, advanced cache management and local export coverage remain outstanding. Do not assume simulator behavior predicts A14 Metal performance.

## Build checkpoint

[Run 51964780461](https://github.com/GzeroOnit/Mini-militia-/actions/runs/51964780461) built device and debug IPAs plus symbols from dfd4a16. Device artifact 17920400722 passed independent Mach-O and bundle validation. The unsigned IPA SHA-256 is ab1df26e5d5d61e78f3130ada450f48828d93b60d4399baa02dda42c7c9d1bb9.

Initial Simulator installation timed out. [Replay 51968424807](https://github.com/GzeroOnit/Mini-militia-/actions/runs/51968424807) launched Project Manager and the editor. Seven checks passed through project save, including adding a textured Sprite2D, closing and reopening the scene. The portrait editor screenshot shows right-side clipping. Try landscape and reduce Editor Settings → Interface → Editor → Appearance → Display Scale if needed. The screenshot acknowledgement expired before Play. Increased capture wait and isolated cleanup timeouts. A macOS 15 replay expired in the runner queue.

## Simulator acceptance

[Replay 52075994751](https://github.com/GzeroOnit/Mini-militia-/actions/runs/52075994751) passed all 29 checks with the original Simulator app and longer capture timeout. See tests/simulator/verified.json. Main, current and custom all ran physics in separate SceneTrees in the editor process. Stop freed each tree and preserved the edited scene. Three samples of tracked engine memory grew by 203,344 bytes overall, insufficient for a leak verdict. Captures show the game at bottom right, partially clipped in portrait. Prioritize fitting the editor minimum width and constraining the game window, then repeat in portrait and landscape. The probe drives EditorInterface, not physical taps. Device signing, Metal, sustained memory, gestures and A14 performance remain unverified.
