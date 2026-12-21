# Continuation checkpoint

The native app and testable engine share a project model. An editable example and a CPU-rendered animation are checked in. See TEST_RESULTS.md and the implementation audit in FEATURE_MATRIX.md. All eight milestones have outstanding work.

The Linux instance has Swift under /workspace/scratch/swift/usr/bin. Set HOME=/workspace/scratch for SwiftPM module caching if the normal home is read-only. No Xcode is installed locally.

GitHub Actions accepted the first build on macos-15. It remained queued and was superseded by the macos-latest revision. Check the latest rigforge run with gh run list -R GzeroOnit/Mini-militia- -b rigforge. Run gh run view with the current ID and --log-failed if it fails. Do not cancel an active build just for documentation. First resolve build errors, then retrieve and inspect attachments, fix visual issues and rerun. Download the unsigned archive only from a successful device job and verify Payload/RigForge.app. Follow ROADMAP.md after the first Apple validation.
