import Foundation
import XCTest
@testable import RigCore

final class DocumentTests: XCTestCase {
    private func projectURL() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try FileManager.default.removeItem(at: folder) }
        return folder.appendingPathComponent("Eye.rigforge")
    }

    private func example() -> Rig {
        var rig = Rig()
        let pixels = Data([255, 0, 0, 128, 0, 255, 0, 255])
        let mesh = Mesh.generate(rgba: pixels, width: 2, height: 1, x: 10, y: 12, step: 2)
        let eye = Layer(name: "Iris", rgba: pixels, width: 2, height: 1, mesh: mesh)
        let look = Parameter(name: "ParamEyeBallX")
        let head = Deformer(name: "Head", pivot: Point(x: 12, y: 12), width: 10, height: 10)
        rig.layers = [eye]
        rig.deformers = [head]
        rig.parameters = [look]
        rig.reparent(object: eye.id, to: head.id)
        rig.setPose(object: eye.id, parameter: look.id, value: 1, translation: Point(x: 3, y: 0))
        rig.setKey(parameter: look.id, time: 0, value: 0)
        rig.setKey(parameter: look.id, time: 1, value: 1)
        return rig
    }

    func testEditableBackupAfterTruncatedWrite() throws {
        let url = try projectURL()
        let backup = ProjectFile.backup(url)
        var rig = example()
        let original = try XCTUnwrap(rig.evaluated(time: 0.5).first)
        try ProjectFile.save(rig, to: url)
        XCTAssertFalse(FileManager.default.fileExists(atPath: backup.path))
        rig.layers[0].name = "Renamed"
        try ProjectFile.save(rig, to: url)
        XCTAssertEqual(try ProjectFile.load(url).layers.first?.name, "Renamed")
        try Data("{".utf8).write(to: url)
        XCTAssertThrowsError(try ProjectFile.load(url))
        var recovered = try ProjectFile.load(backup)
        let layer = try XCTUnwrap(recovered.layers.first)
        XCTAssertEqual(layer.id, original.id)
        XCTAssertEqual(layer.name, "Iris")
        XCTAssertEqual(layer.rgba, original.rgba)
        XCTAssertEqual(layer.parent, rig.deformers.first?.id)
        XCTAssertEqual(recovered.evaluated(time: 0.5).first?.mesh, original.mesh)
        recovered.setKey(parameter: rig.parameters[0].id, time: 1, value: 0)
        XCTAssertEqual(recovered.evaluated(time: 0.5).first?.mesh, layer.mesh)
        XCTAssertNotEqual(layer.mesh, original.mesh)
        try ProjectFile.save(recovered, to: url)
        XCTAssertEqual(try ProjectFile.load(url).evaluated(time: 0.5).first?.mesh, layer.mesh)
    }

    func testInvalidSavePreservesCurrentAndPreviousRevisions() throws {
        let url = try projectURL()
        let backup = ProjectFile.backup(url)
        var rig = example()
        try ProjectFile.save(rig, to: url)
        rig.layers[0].opacity = 0.6
        try ProjectFile.save(rig, to: url)
        let current = try Data(contentsOf: url)
        let previous = try Data(contentsOf: backup)
        XCTAssertNotEqual(current, previous)
        rig.layers[0].rgba = Data()
        XCTAssertThrowsError(try ProjectFile.save(rig, to: url))
        XCTAssertEqual(try Data(contentsOf: url), current)
        XCTAssertEqual(try Data(contentsOf: backup), previous)
    }

    func testRejectUnsupportedVersionAndInvalidReferences() throws {
        let url = try projectURL()
        var rig = example()
        try ProjectFile.save(rig, to: url)
        let data = try Data(contentsOf: url)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["formatVersion"] as? Int, 1)
        json["formatVersion"] = 99
        try JSONSerialization.data(withJSONObject: json).write(to: url)
        XCTAssertThrowsError(try ProjectFile.load(url))
        rig.layers[0].parent = UUID()
        try JSONEncoder().encode(rig).write(to: url)
        XCTAssertThrowsError(try ProjectFile.load(url))
        rig = example()
        rig.layers[0].mesh.indices[0] = Int.max
        try JSONEncoder().encode(rig).write(to: url)
        XCTAssertThrowsError(try ProjectFile.load(url))
    }

    func testHistoryRestoresKeysAndDiscardsAbandonedEdits() throws {
        var history = History()
        var rig = example()
        let before = try XCTUnwrap(rig.evaluated(time: 1).first?.mesh)
        history.checkpoint(rig)
        rig.setKey(parameter: rig.parameters[0].id, time: 1, value: 0)
        let after = try XCTUnwrap(rig.evaluated(time: 1).first?.mesh)
        XCTAssertNotEqual(before, after)
        rig = history.undo(rig)
        XCTAssertEqual(rig.evaluated(time: 1).first?.mesh, before)
        XCTAssertTrue(history.canRedo)
        rig = history.redo(rig)
        XCTAssertEqual(rig.evaluated(time: 1).first?.mesh, after)
        rig = history.undo(rig)
        history.checkpoint(rig)
        rig.layers[0].visible = false
        XCTAssertFalse(history.canRedo)
        XCTAssertEqual(history.redo(rig).layers.first?.visible, false)
        XCTAssertEqual(history.undo(rig).layers.first?.visible, true)
    }

    func testHistoryRetainsLast32Checkpoints() {
        var history = History()
        var rig = Rig()
        for _ in 0..<40 {
            history.checkpoint(rig)
            rig.width += 1
        }
        let latest = rig.width
        for _ in 0..<32 { rig = history.undo(rig) }
        XCTAssertFalse(history.canUndo)
        XCTAssertEqual(history.undo(rig).width, latest - 32)
        for _ in 0..<32 { rig = history.redo(rig) }
        XCTAssertFalse(history.canRedo)
        XCTAssertEqual(rig.width, latest)
    }
}
