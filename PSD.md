# Layered Photoshop artwork

In the drawing app, keep a master copy. Export a layered PSD v1 copy in 8-bit RGB, preferably sRGB. Give each drawable layer a distinct name. Use normal blending and rasterize text, effects, adjustments, vector art, smart objects and clipping groups in that copy when visual fidelity matters. Keep eyes, brows, pupils and other moving elements separate. If import reports unsupported channel compression, re-save with RLE or uncompressed channels.

## Decoder contract

RigCore's `PSD.decode(_:)` accepts file bytes and returns canvas dimensions and an array of pixel layers ordered back to front. Each layer carries its original bounds in top-left canvas coordinates (including negative positions), Unicode or legacy name, available source layer ID, group path, effective visibility and opacity, raw blend key, and tightly packed straight RGBA8. Apply opacity once when compositing. The decoder never substitutes the merged preview. It ignores the composite tail, so successful layer decoding does not validate that preview.

The importer supports raw and PackBits channel data. A basic enabled raster mask on a pixel layer is multiplied into its alpha. Mask density, feather, vector masks, separate real masks, folder masks, custom color profiles and blending ranges are unsupported. Folder visibility propagates and opacity multiplies through nested folders. This approximates isolated group compositing and can differ where children overlap. Group names are metadata, without editable folder nodes in the decoder. Additional PSD metadata and effects can be ignored. The decoder flags common approximations through `warnings`. Check the result against the source.

There is no support for PSB, ZIP channels, 16/32-bit samples, CMYK, grayscale or flattened-only files. Bounds checks limit the canvas and layer dimensions to 30,000 pixels per side, the combined layer and mask area to 33,554,432 pixels, the record count to 4,096 and group depth to 128. Decoded pixels alone can reach 128 MiB, in addition to source bytes and temporary buffers. These are input limits, not measured device capacity. Cancel checks occur at record and channel boundaries.

## Evidence

Run `swift test --filter PSDTests`. Two original ImageMagick-encoded fixtures exercise channel order, PackBits runs and literals, alignment, alpha, opacity, names and visibility. A hand-built fixture covers negative coordinates, Unicode, a raster mask and folder inheritance. The rejection tests exercise malformed runs, truncation, flattened data and unsupported color mode. Producer-specific files from Procreate, ArtStudio Pro and Photoshop still need interoperability testing.
