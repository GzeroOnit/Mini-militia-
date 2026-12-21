# RigForge builds and installation

The checked-in Xcode 16+ project targets iPadOS 17 or newer. The shared RigForge scheme includes a static Swift library, app, XCTest bundle and UI test bundle. Xcode automatically picks up Swift files inside Sources/RigCore, App, Tests/RigCoreTests and UITests. The app bundles Examples/Nova.rigforge. The test target bundles Examples/Nova.psd and Examples/Orbit.psd. No external packages or signing secrets are required. The root Swift package supports independent engine testing with `swift test`.

## Building on GitHub from an iPad

Push to the rigforge branch with Actions enabled and a GitHub-hosted macOS runner available. In Safari, go to the repository’s Actions tab, open **RigForge iPad**, select the run for your commit and check the job log. Manual dispatch is available once GitHub recognizes the workflow on the default branch. A successful device build alone does not establish that simulator tests passed.

The workflow builds Release for generic iOS, validates the arm64 slice and iOS platform, and packages Payload/RigForge.app. A separate Debug build runs XCTest on an installed iPad simulator, preferring the tenth generation. Find the result bundle and extracted attachments under **RigForge-test-results** when available. The workspace test checks button access and captures screenshots for human review. It does not certify visual quality, physical Pencil behavior or hardware performance.

The unsigned artifact uploads after device validation. Check the separate simulator test outcome before installing. To obtain the build, download **RigForge-unsigned** and tap the downloaded ZIP in Files to extract RigForge-unsigned.ipa. Keep the IPA itself intact. No simulator binary belongs in the IPA.

## Installing without a computer

An unsigned IPA cannot be launched directly from Files. On an iPad with an existing working SideStore setup, back up your documents first. Follow your SideStore version’s instructions to connect its local VPN, open My Apps, tap + and select the extracted IPA from Files. Allow SideStore to sign and install, enable Developer Mode if required and refresh before the signature expires. Use only your own authorized credentials through your signing app. If LiveContainer is already set up, use its app import action to select the IPA instead. Neither route has been device-verified for RigForge.

A clean iPad may still require another computer for initial pairing or installing the signing tool. This build does not provide a signing identity or guarantee a computer-free first installation. Check [SideStore](https://docs.sidestore.io/) or [LiveContainer](https://github.com/LiveContainer/LiveContainer) for current prerequisites.

## Local macOS checks

Open RigForge.xcodeproj and choose the RigForge scheme with an iPad simulator. Use Product → Test and inspect attachments in the test report. The exact command-line build, test, result extraction and packaging commands are in .github/workflows/rigforge.yml. For direct device builds in Xcode select your own team and unique bundle ID.

## Verify a downloaded build

For an independently downloaded IPA run `python3 Tools/verify_ipa.py /path/to/RigForge-unsigned.ipa` from the matching source checkout. The checker validates the ZIP, bundled example, iPad-only platform, Mach-O arm64 device load command and absence of a provisioning profile or signature. The SHA-256 value applies to the inner IPA, not the Actions ZIP that contains it. A sideloading tool changes the file when it signs it.

The delivery workflow can create a **draft** containing the IPA and simulator screenshots from a passing run. It checks that the application sources match that run. Drafts remain unpublished and require repository write access to view. Building and testing does not require publishing a release.
