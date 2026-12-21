# Reproduce the example animation

The **Nova** project is a three-second portrait animation, with a layered PSD source, editable project and GIF in Examples. The layers are original vector drawings rasterized by art.py. Orbit is a second, unrelated PSD fixture. The generator requires Python 3 and Pillow (tested with 13.0.0). Neither ships inside the iPad app.

From the repository root, using Swift 6.1 or later and Python with Pillow, run the following commands. The first two rebuild the art and project and are optional for playback. The test creates fresh object UUIDs and saves a backup when replacing a project.

```sh
python3 Tools/art.py
NOVA_OUTPUT="$PWD/Examples/Nova.rigforge" swift test --filter AcceptanceTests
swiftc -O Sources/RigCore/*.swift Tools/main.swift -o /tmp/rigplay
/tmp/rigplay Examples/Nova.rigforge | python3 Tools/export.py Examples/Nova.rigforge /tmp/Nova.gif
```

The test imports both PSDs through RigCore, generates meshes, constructs the rigs using public operations, checks hierarchical motion and the blink, saves and reopens Nova, and tests undo and redo. It exercises the model, not iPad gestures. The GIF verification stage decodes the exported GIF, checks elapsed duration and compares every frame against its source RGB pixels with a mean error tolerance of five levels per channel. This checks encoding and timing, not device rendering parity.

## Portable player

The Swift executable loads a .rigforge v1 file using ProjectFile.load. It samples Rig.evaluated(time:) at frame times starting at zero and ending before duration. It writes consecutive RGB24 frames to standard output, top row first, with no header. It uses a CPU barycentric rasterizer, nearest-neighbor texture sampling and normal compositing over a pale background. It rejects masks. The reference GIF exporter holds frames in memory and limits total pixels to 40 million and frame rate to 100. To play the RGB stream directly with ffplay, set the dimensions and frame rate to the values in your project.

```sh
/tmp/rigplay Examples/Nova.rigforge | ffplay -f rawvideo -pixel_format rgb24 -video_size 384x448 -framerate 20 -
```

The player contains no Nova-specific logic. It is a reference implementation for trusted projects, independent of iPadOS. Its output quality does not predict the quality or speed of the native renderer.
