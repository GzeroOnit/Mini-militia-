# Artist guide

These instructions describe the implemented controls. Simulator and device verification are tracked in TEST_RESULTS.md.

## Start with a copy

Open Projects from the four-square icon and tap Nova under Examples. This opens a copy. Switch to Animate and press Play. Scrub around one second to inspect the closed eyes. Return to Model, select Turn in Parts, then move ParamAngleX. The wireframe shows the grid that influences its children. Use Reset all to return to neutral.

Use Projects → + to choose dimensions before importing into a new canvas. Import on the untouched launch canvas adopts the artwork dimensions. For separate PNGs use aligned images of the same canvas size. The import button accepts a layered PSD, images, a single RigForge document or a single expression. See [PSD limits](PSD.md). Settings → Update artwork replaces pixels by matching name and dimensions while retaining the existing geometry and placement. Check skipped names. Never discard the master artwork.

## Rig your artwork

1. Pick a layer from Parts. Adjust mesh spacing before posing. Smaller spacing adds vertices. Inspect the silhouette and holes. Remeshing can discard base edits.
2. Use Move to translate the selected object, Vertex to pull a control, Insert to split an unbound triangle, and Brush for a radius-based offset. Pinch, rotate and pan with two fingers. Tap Fit to reset the view. A two-finger tap undoes, a three-finger tap redoes.
3. Add a deformer to wrap the selection. Assign more children using their parent menus. Adjust the pivot and angle in Inspector. Keep a neutral base pose while setting up nested parents.
4. Add a parameter, for example AngleX. Edit range sets its limits and neutral. Select the object and tap Three keys. Set the value to the left endpoint, tap + Keyform and drag controls. End posing before adjusting the slider. Repeat on the right. Switching slider values exits recording. **Outside recording, canvas edits change the base.**
5. Bind other objects to the same parameter with the same procedure. Add AngleY. In AngleX → Edit range, choose AngleY as vertical axis. Drag the pad to a corner, choose Edit corner, adjust the grid, and end recording. Corrections add to the independent axes. Use the same axis order each time.
6. For secondary motion bind hair to a separate swing parameter. In the swing parameter settings choose a driver such as AngleZ. Key the driver in Animate. The spring runs on timeline playback and scrubbing.
7. Set visibility, order, opacity and an optional mask in Inspector. A hidden mask can still contribute alpha.

## Animate and share

Pick a parameter track. Scrub to a frame, then move the value slider to set a key. Tap the number for precise frame and value entry. Curve controls affect the following interval. Choose Bézier to expose value handles. Use the duration menu for clip length, fps and timeline zoom. Preview hides the side panels.

Save creates a local document. A successful subsequent save retains one previous version in the gallery menu. Use Share editable project for an independent backup in Files. PNG exports the current evaluated pose. GIF renders the timeline. Expression exchange uses Model slider values and motion exchange uses authored parameter keys. See [compatibility](COMPATIBILITY.md) before exchanging files.

Command-I imports, Command-S saves, Command-Z undoes, Shift-Command-Z redoes, Command-K opens command search and Command-F toggles focus. Space controls playback with the timeline open. In portrait, tap Layers to switch docks.

## Refining a pose

Long-press near an unbound interior vertex to smooth or remove it. Adjust brush strength and falloff in Inspector. Pencil pressure scales brush influence on supported hardware. In the Expressions section, name a preset and press + to capture parameters away from neutral. Select a preset to audition it, adjust the strength, then apply or cancel. Presets survive parameter renames by referring to UUIDs.

## Working with the motion inspector

In Animate, tap the list icon beside Fit to show the selected track's keys. Tap a frame in that list to jump directly to the corresponding key. The track picker below changes which parameter is being edited. Focus hides the docks and keeps transport available in the toolbar. In Model on a narrow screen, tap Layers to swap out Inspector, then use the opposite button to return to Inspector.

For a subtle swing, start with a driver that has visible changes in its keyed values. Select the driven parameter in Model, choose Edit range and assign the driver. Higher frequency catches up more quickly. Higher damping removes bounce. Negative gain reverses direction. Rewind and replay to compare settings.
