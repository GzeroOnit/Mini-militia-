# Engine changes

scripts/fetch.sh verifies SHA-256 of both source archives. GODOT_REV points at official Godot 4.7.2-stable ed1daf0bf001b61586d9930840f2f1394092c079. Godot's MIT license, contributor list and third-party notices are bundled by scripts/package.sh.

The first four Godot patches from [GzeroOnit/Podot](https://github.com/GzeroOnit/Podot/tree/254582383016c242fe3fd55d3e79da78ad4c9a28/patches) are reused with their engine notices. No Xogot code is used.

1. Reentrant startup, in-process instance queue and touch recognition in core.
2. Cleanup of engine singletons and game simulation in a separate SceneTree.
3. Editor run controls, game viewport, project manager checks and mobile behavior.
4. UIKit lifecycle, document picker and scoped bookmarks, drag and drop, pointer, Pencil and keyboard events, crash reports.

Harbor applies these additional edits in order.

* patches/harbor.py installs native/harbor.mm and native/harbor_tick.inc. Creates Projects and seeds Skyline once. Adds Interface → iPad preferences, thermal and available-memory checks, periodic recovery, editor 3D scaling, history and preview limits, storage and log commands.
* input/apply.py adds the native shortcut strip and editor hold gesture. See input/README.md.
* patches/play.py adds game pause and restores timing settings and gesture routing on Stop.

Godot's Swift entry point is linked directly with its C++ editor and Apple platform drivers. native/plugins.cpp registers no native game extensions. Device builds enable Metal and GLES, Simulator uses GLES. The Android editor's subprocess model cannot be used on iPad. The embedded game shares resources, global input, audio and engine state. A game crash may take down the editor. Remote process debugging and isolation are incomplete.
