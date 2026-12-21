# Evidence log

## Linux cloud machine

Swift 6.1.2, Debian x86_64. The full SwiftPM XCTest run passed **24 tests**, 0 failures. This comprises 4 PSD, 5 mesh, 6 evaluator and validation, 5 persistence and undo, 2 interchange and expression, and 2 integrated asset tests. The separate Swift Testing discovery line reports zero because the suite uses XCTest. Reproduce with `swift test`.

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

Swift parsing and OpenStep project syntax checks passed locally. Native compilation, Metal captures, UI tests, actual screenshots, IPA integrity, signing and physical-device testing remain outstanding. See PROGRESS.md for Actions status. The Apple-only capture test is excluded from SwiftPM. It checks PNG mask alpha and draw order and decodes a short GIF. The UI suite opens Nova and captures the three workspaces in both orientations. Neither suite is counted among the local tests.

## Large raster stress

Build and run `swiftc -O Sources/RigCore/*.swift Tools/Stress/main.swift -o /tmp/stress && /tmp/stress`. A synthetic 4096 × 4096 white frame with a transparent center passed exact pixel and mesh round trip with 12,672 vertices. Omitting optional JSON slash escapes reduced the file from 171,543,082 to 90,453,205 bytes. The process peak RSS dropped from 446,548 KiB to 357,064 KiB on Linux. This highly repetitive sample is an extreme case, not a typical compression estimate. All 24 debug tests passed again.
