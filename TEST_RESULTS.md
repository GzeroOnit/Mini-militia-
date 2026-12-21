# Evidence log

## Linux cloud machine

Swift 6.1.2, Debian x86_64. Both debug and release SwiftPM XCTest runs passed **24 tests**, 0 failures. This comprises 4 PSD, 5 mesh, 6 evaluator and validation, 5 persistence and undo, 2 interchange and expression, and 2 integrated asset tests. The separate Swift Testing discovery line reports zero because the suite uses XCTest. Reproduce with `swift test`.

The Nova test uses the public RigCore operations for layered PSD decoding, mesh generation, hierarchy construction, blink, pupils, mouth, tilt, two-axis head movement, corner offsets, secondary hair motion and curve creation. It saves, discards and reloads the rig and checks poses, physics differences, editing and history. Orbit uses an unrelated PSD. These are programmatic acceptance checks. The artist-facing sequence on iPad remains untested.

The [reference player](Tools/README.md) produced a 384 × 448 GIF from the saved project with 60 frames over 3000 ms. The maximum per-channel mean absolute error of decoded GIF frames against source RGB frames was 0.461 on a 255 scale. A separate rest-frame comparison against the flattened source measured 0.562. This does not validate Metal.

The Nova motion and expression writers passed Draft 4 validation using the published JSON schema blocks retrieved from Live2D/CubismSpecs. No external reader or proprietary editor was run.

## Reproducible evaluation benchmark

Run `swiftc -O Sources/RigCore/*.swift Tools/Benchmark/main.swift -o /tmp/rigbench && /tmp/rigbench`. Five warm-up samples, then 180 absolute timeline evaluations per scale. Repeated copies use independent layer and deformer IDs but share parameter tracks, physics and immutable pixels.

|Layers|Vertices|Median ms|95th percentile ms|
|---:|---:|---:|---:|
|19|1997|0.263|1.060|
|76|7988|1.373|2.552|
|228|23964|4.482|6.568|

These are Linux CPU timings for the initial engine. They exclude drawing, UI, decoding, texture transfers and Apple hardware. No FPS, thermal or memory result for iPad is established.

## Apple platform

[GitHub Actions build 50825480222](https://github.com/GzeroOnit/Mini-militia-/actions/runs/50825480222) succeeded at 5987a70 on macos-15-intel. Xcode built the unsigned Release app for generic iOS. The workflow checked the iPhoneOS plist, iPad device family, Nova resource, arm64 executable header, device platform load command and IPA ZIP integrity. The [unsigned build](https://github.com/GzeroOnit/Mini-militia-/actions/runs/50825480222/artifacts/17448616198) is an Actions ZIP containing an IPA.

The iPad Simulator xcodebuild test step, screenshot extraction and [test artifact upload](https://github.com/GzeroOnit/Mini-militia-/actions/runs/50825480222/artifacts/17448437090) succeeded. The scheme includes RigCoreTests and RigForgeUITests. Xcode 16.4 on iPad (10th generation) Simulator reported **26 tests passed, 0 failed, 0 skipped**, and six PNG attachments. The two additional tests cover actual Metal PNG mask and order checks with GIF decoding, and Nova workspace switching, portrait dock access, timeline frame stepping and screenshots. Physical hardware performance, installation and Pencil behavior remain unverified.

## Large raster stress

Build and run `swiftc -O Sources/RigCore/*.swift Tools/Stress/main.swift -o /tmp/stress && /tmp/stress`. A synthetic 4096 × 4096 white frame with a transparent center passed exact pixel and mesh round trip with 12,672 vertices. Omitting optional JSON slash escapes reduced the file from 171,543,082 to 90,453,205 bytes. The process peak RSS dropped from 446,548 KiB to 357,064 KiB on Linux. This highly repetitive sample is an extreme case, not a typical compression estimate. All 24 debug tests passed again.

## Visual QA and binary checks

I inspected all six simulator captures before and after the layout changes, including both orientations of Model, Animate and Preview. The first set exposed a hidden layer dock in portrait, irrelevant Preview toolbar actions and disabled artwork settings in Animate. The revised portrait switch, track inspector and clear Preview canvas are visible in the second set. The main toolbar labels fit. The last visible row of scrolling tracks and parameters can be partially visible near the home indicator. Additional split-view, accessibility text size, physical touch and Pencil checks remain open.

The final draft assets downloaded successfully. Their SHA-256 digests matched GitHub's metadata. The verifier also confirmed the absence of a provisioning profile, embedded signing command and signature folder, plus a byte-identical Nova project.

- RigForge-unsigned.ipa, 937761 bytes, SHA-256 `3e3e15abe1e1653853a4ee2f301d28632f0ac5921b9d283fc89d906133eb2a7d`
- Original iPad-captures.zip, SHA-256 `be5113accdf935e2a1b3007623ebf2056e2f46106f50716b56588113d5d44271`
