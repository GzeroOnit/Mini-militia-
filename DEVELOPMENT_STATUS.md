# Harbor development status

Current gate is Phase 1, launch of the actual editor on iPadOS. Later features in source still require platform testing.

* [4.8 baseline](https://github.com/GzeroOnit/Mini-militia-/actions/runs/51775398804) compiled both editor libraries. The in-process lifecycle patches failed to apply to that version. Switched to 4.7.2.
* [First packaged build attempt](https://github.com/GzeroOnit/Mini-militia-/actions/runs/51798304549) expired in the macOS ARM runner queue.
* [Retry](https://github.com/GzeroOnit/Mini-militia-/actions/runs/51964780461) uses Intel Macs to cross-compile arm64 device and debug applications. Simulator uses an ARM Mac.
* Linux official 4.7.2 passed 45 project checks and 20 desktop editor probe checks. See tests/projects and tests/simulator. These use the desktop process model. The seven changed editor and runtime C++ units also passed syntax checks against generated Linux headers with IOS_ENABLED. UIKit requires Xcode.
* No physical device results. No benchmarks. The 30 and 60 FPS values are targets. Economy, Balanced and Performance use 50%, 80% and 100% of the editor 3D resolution scale and cap preview entries at 64, 160 and 320. The editor cap is left alone during play.

Next inspect build diagnostics and validate the device IPA and symbols. Verify project manager, save/reopen, game tree isolation and teardown in the simulator. Inspect captures. Test signing, repeated Stop, backgrounding, audio, controllers, Pencil, keyboard occlusion, external files and memory pressure on iPad13,18. Virtual mouse, full debugger support, advanced cache management and local export coverage remain outstanding. Do not assume simulator behavior predicts A14 Metal performance.
