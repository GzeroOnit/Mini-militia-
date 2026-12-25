# iPad editor input

The fetch script runs `python3 input/apply.py .work/godot` after applying the pinned engine patches. Use an extracted source directory, since the installer edits two files in place and copies both includes under `drivers/apple_embedded`. Build with the iOS editor target.

## Use

- Tap **Keys** at the side of the editor. Swipe vertically to reach the remaining keys on smaller windows. **Side** switches edges, **More** adds clipboard, editing, arrow and function keys, and **Hide** collapses the strip. These choices persist on the iPad.
- Tap Shift, Ctrl, Alt, Cmd or Space to hold it. Tap again to release. Highlighted modifiers carry over to drags and literal keys, including F5, F6 and F8. For example, hold Shift while tapping arrows to extend a selection.
- Save, Undo, Redo, Cut, Copy, Paste and Dup send the default Apple Command shortcuts. Play and Stop send F5 and F8. These actions clear held modifiers first. Changing strip layout and leaving the app also clear held keys.
- Press a single finger for 0.55 seconds for a right click. Moving over nine points or adding a second finger during the wait disarms it. The embedded game's direct input region, Pencil and indirect pointer bypass the hold gesture. The editor's touchscreen settings control long press and haptics.
- The project manager accepts long press. The shortcut strip appears only in the editor.

## Verification needed on iPad

Check node and filesystem context menus, ordinary tap and drag, two-finger pan and zoom, hardware right-click, sticky Shift during selection, keyboard Cmd+S, and raw finger input inside the game. Change orientation and the window size. Background the editor with Shift held, return and check it has been released. Repeat after switching projects. A successful installer run only verifies that the expected upstream source anchors are present.
