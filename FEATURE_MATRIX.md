# RigForge compatibility baseline
All rows initially planned. See implementation audit below for changes. No Cubism binary compatibility.
|Tutorial concept|Independent workflow|
|---|---|
|Modeling, parts, PSD updates|Import aligned pixel layers, preserve identity on replacement|
|ArtMesh automatic/manual|Alpha occupancy triangulation and vertex editing|
|Warp and rotation|Control grid and pivot parents|
|Parameters, keyforms, blend shapes|Sample pose offsets, combine axes and corner corrections|
|Clipping and draw order|Composite masks and ordered textures|
|Glue, skinning|Weighted vertex constraints|
|Physics|Fixed step secondary motion|
|Animation, motion curves|Key parameter tracks, sample at playback/export time|
|Atlas, expressions, validation|Pack textures, store pose presets, check references|
|Animation export|Render evaluated frames|
 
Research baseline from the assignment and [official file specs](https://github.com/Live2D/CubismSpecs/tree/master/FileFormats). Editor manual and Procreate, Lucky Clan, Affinity, Clip Studio and ToonSquid sites denied by network proxy. Pending direct verification of their current workflows.

## Implementation audit

**Core tested** means local Linux XCTest coverage of at least the named operations. **Native source** means written and parsed only unless TEST_RESULTS.md includes Apple build evidence. No row certifies a complete milestone.

|Area|Implemented evidence|Remaining work|
|---|---|---|
|Projects|Core tested JSON round trip, atomic replacement, recovery copy, bounded undo/redo. Native source includes gallery, new, open, rename, duplicate, trash, autosave, sharing.|Automatic recovery prompting, folders, thumbnails at scale, later migrations|
|Art|Core tested PSD raw, RLE, transparency, group metadata, raster mask, alignment. Native PNG and name-based replacement.|Editable PSD groups, mapping UI, other PSD features, producer testing|
|Mesh|Core tested adaptive triangles, islands, hole, insert, remove, flip, subdivision, smoothing and UVs. Native move, insert, remove, smooth, brush, subdivide.|Edge tools in UI, multi-selection, mirror UI, constrained contours|
|Deformation|Core tested nested warp and rotation and cycle rejection. Inspector grid and pivot source.|Pose-preserving reparenting, glue, skinning, paths|
|Model|Core tested mixed influences, corner corrections and expression mixing. Sliders, key marks, pad and keyed edits in source.|Parameter folders, comprehensive editing, arbitrary multidimensional lattices|
|Rendering|Simulator capture tests passed for mask alpha and order. Metal source includes normal compositing, ordered layers, opacity, single inverse or regular mask, overlay, cached texture and index buffers.|Further pixel verification, other blend modes, multiple masks, animated order, atlas, antialiasing|
|Physics|Core tested deterministic spring, timeline seeking and damping. UI driver assignment.|Chains, force visualization, live drag, group controls|
|Animation|Core tested tracks, curve types and seeking. Native timeline includes keys, numerical edits, curve controls, playback, zoom, preview.|Audio, onion skin, multi-key tools, track types beyond parameters|
|Export|Portable CPU GIF generated and verified. Core tested motion and expression subset. PNG and GIF in native source.|Native output QA, MP4, sequences, atlas, full runtime verification|
|Interface|SwiftUI docks, handedness, focus, palette, UIKit gestures and Pencil pressure in source.|More device inspection, resize handles, docking freedom, lasso, advanced preview and physical input QA|
