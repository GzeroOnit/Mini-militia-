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
