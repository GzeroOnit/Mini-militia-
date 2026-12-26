# Harbor

A native iPad build of the Godot 4.7.2 editor. Development in progress. See [build status](DEVELOPMENT_STATUS.md), [engine changes](PATCHES.md), [Xcode setup](tools/xcode/README.md), [controls](input/README.md) and [sample games](Examples/README.md).

## On iPad

After a successful device build, download the Harbor-device artifact from GitHub Actions while signed in. Extract the ZIP in Files and select the IPA in an already configured signing app such as SideStore. The device application needs signing and periodic refresh. Initial signer setup may require another device. No Apple credentials belong in this repository. LiveContainer and free signing have not been tested.

The app targets iPadOS 17 or later. Look for Skyline in Project Manager or scan On My iPad → Harbor → Projects. Open the project, wait for imports, and press Play. Use the floating game window controls to pause, restart, maximize or stop. Tap Keys for shortcuts. The editor and game share a process, so save first and only open trusted projects.

Use Project → Pack Project as ZIP for a source backup outside the project directory. Check the ZIP before removing anything. Recovery scenes in Harbor/Recovery are snapshots of the active changed scene. Copy one into its original project under a new name to open it with its dependencies. Unsaved unnamed scenes can share a recovery slot. Script autosave defaults to 60 seconds. Project Manager also offers recovery mode to troubleshoot plugins.

Project → Storage and Thumbnails reports local storage and clears generated preview images. Project → Save Output Log to Files writes to Harbor/Diagnostics. Review the log for private paths or game output before sharing.

See [optional game exports](tools/export/README.md). The workflow template runs separately in a trusted game repository. Local export templates, platform SDKs and mobile signing require further validation.
