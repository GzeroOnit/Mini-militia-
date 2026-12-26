# Desktop project regression suite

Use the official [Godot 4.7.2 release](https://github.com/godotengine/godot/releases/tag/4.7.2-stable) Linux x86-64 standard **editor**, Python 3 and the repository root. The test harness uses the Python standard library. On Linux, with the archive and checksum file in the current directory, run

```sh
grep '  Godot_v4.7.2-stable_linux.x86_64.zip$' SHA512-SUMS.txt | sha512sum -c -
unzip Godot_v4.7.2-stable_linux.x86_64.zip
GODOT="$PWD/Godot_v4.7.2-stable_linux.x86_64" python3 tests/projects/run.py
```

The runner imports temporary copies of all four [projects](../../Examples/README.md), sets isolated XDG paths, runs each main scene and tests with a fixed physics clock. It checks exit codes, error output and expected results. It creates broken scripts only in a temporary copy during the diagnostic tests. No live project files change. Allow loopback connections for the editor's GDScript language server and its game debugger.

## Coverage

| Request | Linux test |
| --- | --- |
| 1. Basic editor | A temporary EditorPlugin builds a Node2D with a textured Sprite2D, packs it, opens it via EditorInterface, moves the sprite and saves. A fresh process checks the saved coordinates. Thumbnail creation is disabled in headless mode. Project Manager gestures are outside this test. |
| 2. Platformer | Simulate multi-touch through the viewport, run, jump, land and stop. Force a fall to check respawn. Collect every spark using the touch controls. |
| 3. Fighting game | Exercise movement, idle, crouch, jump, strike, damage, cooldown and ducking. Freeze the opponent's AI to isolate hitbox overlap and animation changes. |
| 4. GDScript | Tap the kite, check signal delivery and capture printed angle. Request Node2D.position completion through the editor's language server. Assert a parse diagnostic and a runtime bounds error. |
| 5. 3D | Verify imported GLB geometry, material, active camera, light, animated transform, rigid body resting height and launch velocity after a tap. |
| 6. Stability | Import eight extra SVG textures. Inject pause and resume notifications. Load, instantiate and free Skyline 40 times, checking the root is empty each time. Fail if tracked static allocations grow by at least 1 MiB from cycle 5 to 40. |
| 7. Compatibility | Modify a standard scene resource, write it as text and reload it in the stock editor executable in another process. |

The editor plugin also runs **Play Project**, **Run Current Scene** and **Run Custom Scene** in succession. A temporary autoload writes the actual scene path after two frames. Each step verifies the path, checks that the editor reports a running game, requests Stop and checks the resulting editor state. Stock Linux Godot uses child processes here.

## Observed results

The Linux x86-64 run used the official `4.7.2.stable.official.ed1daf0bf` standard editor. Its archive matched the published SHA-512 manifest. SHA-256 was `cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4`.

- [Headless run log](linux-4.7.2.log) includes 45 passing checks and a successful exit. The two diagnostic checks deliberately trigger errors.
- Godot's tracked static allocation rose from 27,027,365 bytes at cycle 5 to 27,030,765 at cycle 40. This is a narrow regression check on Linux. It gives no estimate of device RAM, GPU allocations or long-term leaks.
- Separately, all four projects rendered with desktop OpenGL Compatibility using Xvfb and Mesa llvmpipe at 960 × 540. Visual inspection of the third frame led to a wider Observatory camera view and a shorter title. The updated view was rendered and inspected again.

## Remaining device checks

These tests establish desktop compatibility of the examples. A physical iPad is still needed to verify touch and Pencil routing, IME and autocomplete popups, backgrounding, project-manager workflows, in-process Play/Stop, memory pressure and Metal rendering.

For a round trip, transfer a clean copy of FirstScene to the iPad. In the editor, move the sprite and save. Reopen in the editor, run the scene and tap once. Confirm a 45-degree rotation with matching Output, stop and confirm the saved position remains. Return the project to desktop Godot 4.7.2 without `.godot` and verify the saved position and script still work. Repeat Play/Stop while switching among the other examples, monitoring process memory and editor state after returning from the background.
