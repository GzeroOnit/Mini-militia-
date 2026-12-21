# Limitations and release blockers

- Unsigned device build and simulator test command passed. Actual tablet interaction needs verification. No device memory budget or 60 FPS claim. All six revised simulator screenshots were reviewed. Scrolling docks may show a partial row at the bottom.
- Local projects embed original raster pixels as base64, not the complete PSD source or layered effects. Large documents can have high peak memory during JSON coding or undo. One previous version survives. Recovery is manual. No checksum detects syntactically valid pixel corruption.
- Only supported raster channels import. Group paths are decoded but lost on conversion. Replacing artwork assumes unchanged bounds and UV alignment. Renames and size changes require manual work. Keep copies.
- Coarse adaptive meshes can bridge narrow holes. Vertex edits on rotated or warped parents use local offsets, so precise screen tracking may drift. Deformation can fold at extreme values. Reparenting can visibly move art.
- Layer masks take one source with its own base alpha. Nested masks and blend modes beyond normal are unsupported. The portable player rejects masks and has a different filter from Metal.
- Physics replays from time zero on each seek. Long clips can be expensive. No gravity chains, sound, MP4, atlases, skinning, glue, live tracking or Cubism binary formats.
- Device-only concerns include gesture arbitration, stylus force, memory warnings, background save completion and keyboard layout. Some controls may need further spacing changes after screenshots. Project files should come from trusted sources.
