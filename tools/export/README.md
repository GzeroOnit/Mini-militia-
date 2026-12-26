# Optional game builds on GitHub Actions

This is a manually enabled workflow for **standard Godot 4.7.2 games**. It produces game files on an Ubuntu runner. Harbor stays offline during ordinary editing and Play. This workflow does not build or sign Harbor.

## From an iPad

1. Put the trusted game source in a GitHub repository, including `project.godot`, scenes, scripts, assets, import sidecars and UIDs. Keep `.godot/` and private keys out of Git. When starting with a source ZIP, extract its contents in Files first. The workflow expects a directory.
2. In that repository keep `tools/export/export.py` and `tools/export/presets.cfg` at those exact paths. Copy `game-export.yml.example` to `.github/workflows/game-export.yml` on the default branch. This template has no push or pull request triggers. Only enable it for code you trust because importing projects can run editor scripts.
3. In GitHub open **Actions → Export Godot game → Run workflow**. Enter the project folder relative to the repository, for example `Examples/Skyline` or `.` for the root. Select a target and run the workflow. The default PCK target avoids downloading the large export templates.
4. On success download the game artifact from the run summary. Extract the outer archive in Files. Each selected platform has its own ZIP.

| Target | Artifact contents and use |
| --- | --- |
| pck | `Game.pck`, packaged with the Linux preset. Supply it to a matching Godot 4.7.2 runtime with `--main-pack Game.pck`. This is a resource package. |
| web | Single-threaded WebAssembly, JS, page and companion files. Use a WebGL 2 compatible project. Serve the extracted folder over HTTP or HTTPS with `index.html` at its root. |
| windows | Unsigned x86-64 `Game.exe` with `Game.pck`. Keep them together. |
| linux | x86-64 `Game.x86_64` with `Game.pck`. Use `chmod +x Game.x86_64` if the extractor dropped file permissions. |
| android | ARM64 `Game-debug.apk` signed with a new disposable debug key. Updates from another run require uninstalling the previous APK, which may erase game saves. No release keys, store signing or Gradle-based plugins. |
| all | All five builds in one job with a shared import. |

## Reproducibility and constraints

The script uses Python 3.11+, curl and an x86-64 Linux host. It checks the official editor and template archives against the pinned [Godot release SHA-512 sums](https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/SHA512-SUMS.txt) before extraction. Non-PCK targets fetch the standard 1.28 GB template bundle once per job and extract only the selected runtimes. Android additionally uses JDK 17, Android SDK platform tools and build tools 36.1.0 from the hosted runner and SDK Manager.

For a local Linux run, use a fresh output directory outside the game.

```sh
python3 tools/export/export.py Examples/Skyline pck out/game-files --cache .cache/game-archives
```

The runner copies the project to a temporary directory, supplies its own presets there and enables ETC2/ASTC imports there for Web and Android. The original project and export presets remain untouched. These presets target GDScript projects using standard resources. Customize `presets.cfg` for extra data files, Android permissions, or project-specific settings. Native extensions, C#, custom templates, desktop code signing and iOS exports are outside these presets. Export checks cover file signatures, required companions and Android APK signatures. Test each build on its target before distribution. Include the applicable Godot, third-party and asset license notices when sharing games.
