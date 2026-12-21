# Following a Cubism modeling lesson

|When the instructor does this|In RigForge|
|---|---|
|Import PSD|Import the raster-layer PSD copy. Check alignment and warnings.|
|Auto-generate ArtMesh|Import already meshes each layer. Use Inspector → Generate mesh for a different spacing before keying.|
|Edit mesh manually|Use Vertex or Insert. Finish topology before binding.|
|Create warp deformer|Select the child, Add deformer, adjust grid. Assign sibling parents separately.|
|Create rotation deformer|Use the same deformer type and set its pivot and angle.|
|Make Angle X|+ Parameter → AngleX. Match range to the lesson, often −30 to +30.|
|Add three keyforms|Select the object and axis. Use Three keys.|
|Set left and right poses|At each endpoint enable Keyform, drag grid points or adjust keyed angle, then end posing.|
|Combine Angle Y|Create independent Y poses, pair X with Y in Edit range and test the pad.|
|Synthesize corners|Move to each non-neutral extreme pair and record an additive correction using Edit corner. There is no automatic synthesis tool.|
|Test head movement|Sweep the pad in Model. Key both tracks for motion in Preview.|
|Clip pupils|Assign eye white as the pupil layer mask.|
|Make an animation scene|Animate the current document's single timeline.|
|Export runtime model|Share the .rigforge project for the reference player. It cannot load in a Cubism runtime.|

Stop at lessons requiring glue, skinning, atlas authoring, proprietary model compilation or parameter combinations beyond pairwise corrections. Those steps have no equivalent here yet.
