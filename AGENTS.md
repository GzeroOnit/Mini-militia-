# Continuing RigForge

Work from the existing checkout on the rigforge branch. Preserve the unrelated legacy project. Read PROGRESS.md, FEATURE_MATRIX.md and KNOWN_ISSUES.md before changing behavior. Keep all evaluation independent of SwiftUI. Do not include proprietary SDKs or assets. Never check in signing identities or provisioning profiles.

Run swift test for the portable implementation. Use the public operations exercised by Tests/RigCoreTests/AcceptanceTests.swift and follow Tools/README.md for fixture regeneration. A new fixture gets new UUIDs. Do not commit build products or backup files.

Use the shared Xcode scheme and .github/workflows/rigforge.yml for Apple builds. Inspect action logs and actual screenshots before claiming platform success. Track test outcomes by environment. Keep compatibility claims limited to files tested. Store sample art and documentation separately from app and test sources. Keep the Xcode target membership of the renderer in sync with CaptureTests.
