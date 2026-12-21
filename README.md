# RigForge

Native iPadOS 17+ editor in development. Version 0.1.0 has an [unsigned device build and 26 passing simulator tests](https://github.com/GzeroOnit/Mini-militia-/actions/runs/50825480222). The Swift engine, sample art and CPU reference player run independently of the tablet interface. See [test evidence](TEST_RESULTS.md) before relying on this for artwork. Keep a separate master PSD.

[Editable Nova project](Examples/Nova.rigforge) · [Layered PSD](Examples/Nova.psd) · [Second fixture](Examples/Orbit.psd) · [Player and export instructions](Tools/README.md)

![Nova rendered by the CPU player](Examples/Nova.gif)

This is an animation export, not a screenshot of the iPad editor.

- [Artist guide](GUIDE.md) and [tutorial translation](TUTORIALS.md)
- [Build and sideload](BUILD.md)
- [Compatibility](COMPATIBILITY.md), [feature matrix](FEATURE_MATRIX.md) and [limitations](KNOWN_ISSUES.md)
- [Architecture](ARCHITECTURE.md), [progress](PROGRESS.md) and [roadmap](ROADMAP.md)
- [Dependency notes](THIRD_PARTY_LICENSES.md)

Run `swift test` for the portable engine. RigForge is independent of Live2D and includes no Cubism SDK. The unrelated [earlier project](LEGACY.md) remains in its original subdirectories outside the Xcode targets.
