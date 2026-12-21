import Foundation
import XCTest
@testable import RigCore

final class PSDTests: XCTestCase {
    // Original two-layer files encoded independently with ImageMagick.
    private let raw = Data(base64Encoded: "OEJQUwABAAAAAAAAAAQAAAADAAAABAAIAAMAAAAAAAAAAAAAAL4AAAC2//4AAAAAAAAAAAAAAAIAAAACAAQAAAAAAAYAAQAAAAYAAgAAAAb//wAAAAY4QklNbXJvbv8AAQAAAAAQAAAAAAAAAAAGQm90dG9tAAAAAAAAAAAAAAAAAQAAAAEABAAAAAAAAwABAAAAAwACAAAAA///AAAAAzhCSU1tcm9u/wABAAAAAAwAAAAAAAAAAANUb3AAAP////8AAAAAAAAAAAAAAAAAAP////8AAAAAAAAAAP8AAP8AAAAAAAAAAAAAAAAAAAAAAACAgICAgICAgICAgIAAAAAAAAAAAAAAAAD///////////////8=")!
    private let rle = Data(base64Encoded: "OEJQUwABAAAAAAAAAAQAAAAGAAAACAAIAAMAAAAAAAAAAAAAAOYAAADe//4AAAAEAAAAAwAAAAYAAAAHAAQAAAAAAAwAAQAAAAwAAgAAAAz//wAAAAw4QklNbXJvbv8AAQAAAAAQAAAAAAAAAAAGQm90dG9tAAAAAAQAAAADAAAABQAAAAQABAAAAAAABwABAAAABwACAAAAB///AAAABzhCSU1tcm9u/wABAAAAAAwAAAAAAAAAAANUb3AAAQADAAP9/4D9/4AAAQADAAP9AID9AIAAAQADAAP9AID9AIAAAQADAAP9/4D9/4AAAQADAACAAAEAAwAAgAABAAMA/4AAAQADAICAAAAAAAABAAMAAwADAAMAAwADAAMAAwADAAMAAwADAAMAAwADAAMAAwADAAMAAwADAAMAAwAD+QCA+QCA+QCA+QCA+QCA+QCA+YCA+YCA+YCA+YCA+YCA+YCA+QCA+QCA+QCA+QCA+QCA+QCA+f+A+f+A+f+A+f+A+f+A+f+A")!

    func testRawAndLayerOrder() throws {
        let document = try PSD.decode(raw)
        XCTAssertEqual(document.width, 4)
        XCTAssertEqual(document.height, 3)
        XCTAssertEqual(document.layers.map { $0.name }, ["Bottom", "Top"])
        XCTAssertEqual(document.layers.first?.rgba.prefix(4), Data([255, 0, 0, 255]))
        XCTAssertEqual(document.layers.last?.rgba, Data([0, 0, 255, 255]))
    }

    func testRLEAlignmentOpacityAndAlpha() throws {
        var input = rle
        input[0xa8] = 127 // Top opacity
        input[0xaa] = 2   // hidden
        let doc = try PSD.decode(input)
        let top = try XCTUnwrap(doc.layers.last)
        XCTAssertEqual(top.x, 3)
        XCTAssertEqual(top.y, 4)
        XCTAssertEqual(top.rgba, Data([0, 0, 255, 128]))
        XCTAssertEqual(top.opacity, 127.0 / 255)
        XCTAssertFalse(top.visible)
        XCTAssertEqual(doc.layers.first?.rgba.count, 32)
    }

    func testRejectBrokenRowsAndTruncation() {
        for length in 0..<268 {
            XCTAssertThrowsError(try PSD.decode(rle.prefix(length)))
        }
        var input = rle
        input[0xc2] = 129 // 128 pixels in a four-pixel row
        XCTAssertThrowsError(try PSD.decode(input))
        input = raw
        input[25] = 4 // CMYK
        XCTAssertThrowsError(try PSD.decode(input))
        input = raw
        input[37] = 0 // no layer section, never use composite fallback
        XCTAssertThrowsError(try PSD.decode(input))
    }

    func testGroupVisibilityMaskAndUnicodeName() throws {
        // Hidden, half-opacity folder with a two-pixel child. The raster mask covers
        // the right pixel, and its default outside the rectangle is zero.
        let file = Data(base64Encoded: "OEJQUwABAAAAAAAAAAMAAAACAAAAAgAIAAMAAAAAAAAAAAAAAUwAAAFEAAMAAAAAAAAAAAAAAAAAAAAAAAA4QklNbm9ybf8AAAAAAAAyAAAAAAAAAAAAAAAAOEJJTWx1bmkAAAAKAAAAAwBlAG4AZDhCSU1sc2N0AAAABAAAAAMAAAAB/////wAAAAIAAAABAAUAAAAAAAQAAQAAAAQAAgAAAAT//wAAAAT//gAAAAM4QklNbm9ybcgAAAAAAABEAAAAFAAAAAEAAAAAAAAAAgAAAAEAAAAAAAAAAAAAAAA4QklNbHVuaQAAAAgAAAACd7NbVDhCSU1seWlkAAAABAAAAHsAAAAAAAAAAAAAAAAAAAAAAAA4QklNbm9ybYAAAgAAAAA0AAAAAAAAAAAAAAAAOEJJTWx1bmkAAAAMAAAABABFAHkAZQBzOEJJTWxzY3QAAAAEAAAAAQAAAAAAAP//AAAAAAAAgIAAAIAAAAAAAAAAAAAAAAAAAAAAAAAA")!
        let doc = try PSD.decode(file)
        XCTAssertEqual(doc.layers.count, 1)
        let eye = try XCTUnwrap(doc.layers.first)
        XCTAssertEqual(eye.groups, ["Eyes"])
        XCTAssertEqual(eye.name, "瞳孔")
        XCTAssertEqual(eye.sourceID, 123)
        XCTAssertEqual(eye.x, -1)
        XCTAssertEqual(eye.rgba, Data([0, 255, 0, 0, 0, 255, 0, 64]))
        XCTAssertEqual(eye.opacity, (128.0 / 255) * (200.0 / 255))
        XCTAssertFalse(eye.visible)
        XCTAssertFalse(doc.warnings.isEmpty)
    }
}
