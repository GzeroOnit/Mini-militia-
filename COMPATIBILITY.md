# Format boundaries

The implementation uses independent code. The official [CubismSpecs file descriptions](https://github.com/Live2D/CubismSpecs/tree/master/FileFormats) for motion, expression, physics and settings were accessible through GitHub. Direct access to the editor manual and iPad reference sites returned proxy errors. Verification against current editor workflows remains open.

|Format|Technical and licensing status|
|---|---|
|PSD v1|Read supported 8-bit RGB raster layers. See [decoder contract](PSD.md). No PSD writer.|
|PNG and GIF|Apple decoding for PNG and ImageIO output in app. Separate reference GIF generator uses Pillow.|
|.motion3.json|Experimental parameter-only writer. External IDs are parameter names. Emits linear, stepped and restricted cubic curves with boundary holds. No user events, physics baking or import.|
|.exp3.json|Experimental current parameter snapshot using Overwrite. Reader applies Add, Multiply or Overwrite by exact name, clamps to local ranges and rejects unknown targets. Fade timing ignored.|
|.physics3.json|Public schema describes inputs, outputs, normalization and particles. Independent single springs have different dynamics. No converter or equivalence claim.|
|.model3.json|Public settings describe files and groups. Settings require matching external model data. No writer or loader.|
|.moc3|Compiled runtime model. No compiler or redistribution rights established. Unsupported.|
|.cmo3|Editable modeling file. No verified public authoring contract or licensed writer. Unsupported.|
|.can3|Editable scene file. No verified public authoring contract or licensed writer. Unsupported.|

Matching JSON structure alone cannot guarantee runtime behavior. Match names, units and ranges to the receiving model. No Cubism product was used to test loading. Public format descriptions do not grant rights to proprietary binaries, branding or SDK distribution. Review applicable terms before commercial distribution.

## Independent format

The v1 runtime and authoring document are the same UTF-8 JSON file. The root contains formatVersion (absent means 1), width, height, layers in back-to-front order, deformers, parameters, poses, physics, duration in seconds and fps. UUID references bind parents, masks, poses and springs. A layer stores base64 straight RGBA8 pixels in row-major order, width, height, visibility, lock, opacity, mesh and optional parent and mask. Positions are top-left pixel coordinates. UVs are normalized top-left texture coordinates. Each consecutive index triple describes one triangle. Angles are degrees. See the Codable definitions in Sources/RigCore and the [player instructions](Tools/README.md). The player accepts trusted documents without masks. Do not rename a project to a proprietary file extension.

## Sources and limits of the review

The official [Native Samples](https://github.com/Live2D/CubismNativeSamples) and [Web Samples](https://github.com/Live2D/CubismWebSamples) describe loading models produced by the editor. They provide no evidence for an independent model compiler. The [Native Samples license](https://github.com/Live2D/CubismNativeSamples/blob/develop/LICENSE.md) refers business users to an SDK release license. RigForge uses neither sample code nor SDK binaries. We have not obtained a license to distribute Live2D components.

The reviewed model settings schema requires references to a Moc and textures. The physics description includes input weights and reflection, normalization ranges, force vectors and particle state. These requirements guided the decision to omit those exports until a faithful implementation can be tested. See the public descriptions for [motion](https://github.com/Live2D/CubismSpecs/blob/master/FileFormats/motion3.json.md), [expression](https://github.com/Live2D/CubismSpecs/blob/master/FileFormats/exp3.json.md), [physics](https://github.com/Live2D/CubismSpecs/blob/master/FileFormats/physics3.json.md) and [settings](https://github.com/Live2D/CubismSpecs/blob/master/FileFormats/model3.json.md).
