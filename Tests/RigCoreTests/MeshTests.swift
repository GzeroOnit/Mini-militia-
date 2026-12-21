import XCTest
import RigCore

final class MeshTests: XCTestCase {
    private func square(step: Int = 10) -> Mesh {
        Mesh.generate(rgba: Data(repeating: 255, count: 400),
                      width: 10, height: 10, x: 0, y: 0, step: step)
    }

    func testSilhouetteHoleAndSeparateIsland() {
        var bytes = Data(repeating: 0, count: 7 * 5 * 4)
        for y in 0..<5 {
            for x in 0..<5 where x == 0 || x == 4 || y == 0 || y == 4 {
                bytes[(y * 7 + x) * 4 + 3] = 255
            }
        }
        bytes[6 * 4 + 3] = 1
        let m = Mesh.generate(rgba: bytes, width: 7, height: 5, x: -3, y: 1, step: 1)
        XCTAssertTrue(m.isValid)
        XCTAssertEqual(m.indices.count, 17 * 6)
        XCTAssertFalse(m.vertices.contains(Point(x: -1, y: 3)))
        XCTAssertEqual(m.vertices.first, Point(x: -3, y: 1))
        for (p,uv) in zip(m.vertices,m.uv) {
            XCTAssertEqual(p.x + 3, uv.x * 7, accuracy: 1e-10)
            XCTAssertEqual(p.y - 1, uv.y * 5, accuracy: 1e-10)
        }
    }

    func testRefinedBorderHasWeldedEdge() {
        var bytes = Data(repeating: 255, count: 8 * 4 * 4)
        for y in 0..<4 {
            for x in 6..<8 { bytes[(y * 8 + x) * 4 + 3] = 0 }
        }
        let m = Mesh.generate(rgba: bytes, width: 8, height: 4, x: 0, y: 0, step: 4)
        XCTAssertTrue(m.isValid)
        XCTAssertEqual(m.vertices.map(\.x).max(), 6)
        let ids = m.vertices.indices.filter { m.vertices[$0] == Point(x: 4, y: 2) }
        XCTAssertEqual(ids.count, 1)
        XCTAssertGreaterThanOrEqual(m.indices.filter { $0 == ids.first }.count, 4)
    }

    func testInvalidInputs() {
        XCTAssertTrue(Mesh.generate(rgba: Data(), width: Int.max, height: 100, x: 0, y: 0, step: 1).indices.isEmpty)
        XCTAssertTrue(Mesh.generate(rgba: Data(count: 16), width: 2, height: 2, x: 0, y: 0, step: 1).vertices.isEmpty)
        var m = square()
        m.indices[0] = -1
        XCTAssertFalse(m.isValid)
        XCTAssertFalse(m.subdivide())
        m = square()
        m.uv[2].x = 1.1
        XCTAssertFalse(m.isValid)
        m = square()
        m.vertices[0] = m.vertices[1]
        XCTAssertFalse(m.isValid)
    }

    func testInsertionDeletionAndFlipping() throws {
        var m = square()
        let original = m
        XCTAssertNil(m.insert(at: Point(x: 11, y: 2)))
        XCTAssertFalse(m.move(0,to: Point(x: 10,y: 0)))
        XCTAssertEqual(m, original)
        let center = try XCTUnwrap(m.insert(at: Point(x: 5,y: 5)))
        XCTAssertEqual(m.indices.count,12)
        XCTAssertEqual(m.uv[center], Point(x: 0.5,y: 0.5))
        XCTAssertTrue(m.remove(center))
        XCTAssertEqual(m.uv, original.uv)
        XCTAssertEqual(m.indices.count,6)
        m = original
        XCTAssertFalse(m.flip(0,1))
        XCTAssertTrue(m.flip(0,2))
        XCTAssertTrue(m.isValid)
        let p = try XCTUnwrap(m.insert(at: Point(x: 3,y: 2)))
        XCTAssertEqual(m.uv[p].x, 0.3, accuracy: 1e-10)
        XCTAssertTrue(m.remove(p))
        XCTAssertFalse(m.remove(0))
    }

    func testSubdivisionBrushSmoothingMirror() {
        var m = square()
        XCTAssertTrue(m.subdivide())
        XCTAssertEqual(m.vertices.count,9)
        XCTAssertEqual(m.indices.count,24)
        let originalUV = m.uv
        XCTAssertTrue(m.brush(at: Point(x: 5,y: 5), delta: Point(x: 2,y: 0), radius: 3, strength: 0.5))
        guard let id = m.vertices.firstIndex(of: Point(x: 6,y: 5)) else { return XCTFail("Missing center") }
        XCTAssertTrue(m.smooth([id], strength: 1))
        XCTAssertEqual(m.vertices[id],Point(x: 5,y: 5))
        XCTAssertTrue(m.mirror(horizontal: true, axis: 5))
        XCTAssertEqual(m.vertices[0],Point(x: 10,y: 0))
        XCTAssertEqual(m.uv,originalUV)
        XCTAssertTrue(m.isValid)
    }
}
