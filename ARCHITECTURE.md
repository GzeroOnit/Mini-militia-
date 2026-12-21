# Design

RigCore is a Foundation-only Swift target shared by SwiftPM and the Xcode project. App links the static library. Tools compiles against the same Swift source. No networking or account is required for editing.

- PSD.swift decodes records into bounded raster channels. Studio converts pixels into mesh layers. Group metadata and non-normal blend keys do not survive that conversion.
- Mesh.swift owns alpha-aware generation and topology edits. Vertex coordinates and UVs are separate. Keyed layers reject UI topology changes to preserve the vertex correspondence.
- Rig.swift stores UUID-addressed values. Animation samples tracks at absolute time. Physics replays fixed steps from rest. Single-axis offsets sum with product-weighted corner corrections before applying the parent chain. Cages interpolate control offsets with Catmull-Rom and apply scale and rotation about a pivot. Evaluation returns copies and leaves the rest shape intact.
- Document.swift validates Codable snapshots, atomically writes JSON and retains one previous file. History holds 32 value snapshots with Swift copy-on-write. Large asset replacements can still consume substantial memory. Studio serializes import, save and export work on a utility queue. Gestures and document mutations run on the UI thread.
- Stage bridges UIKit gestures and the Metal surface. Renderer premultiplies uploaded texture colors, caches textures and triangle buffers, renders one alpha mask pass as needed and uses the same shader for capture. Overlay paths are separate from exported art.
- Editor composes Library, Inspector, Parameters and Timeline. The editing tool and workspace are independent. Interchange.swift owns parameter interchange and has no SDK dependency.
