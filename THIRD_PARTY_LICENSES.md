# Third-party inventory

The iPad targets have no external package dependencies. Swift, SwiftUI, UIKit, Metal, Accelerate, ImageIO, Foundation and SF Symbols are used via the Apple toolchain and platform APIs. Distribution remains subject to Apple terms. No proprietary Live2D software, art or documentation text is bundled.

Development tools outside the app include Swift on Linux (Apache 2.0 with Runtime Library Exception), Python (PSF license), Pillow for original fixture generation and GIF verification (HPND/PIL license), jsonschema for local format verification (MIT), and GitHub Actions checkout and upload-artifact (MIT). No copies of those packages ship as app resources. Generated raster fixtures are independent artwork. Optional ffplay is an external player whose license depends on its build. No FFmpeg binary is bundled. Legacy directories have separate dependencies and are excluded from RigForge.
