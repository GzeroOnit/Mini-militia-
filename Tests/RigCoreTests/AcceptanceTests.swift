import Foundation
import XCTest
import RigCore

final class AcceptanceTests: XCTestCase {
    private func load(_ name: String) throws -> Rig {
        let local = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Examples/\(name).psd")
        let file = Bundle(for: AcceptanceTests.self).url(forResource: name, withExtension: "psd")
            ?? Bundle.main.url(forResource: name, withExtension: "psd") ?? local
        let psd = try PSD.decode(Data(contentsOf: file))
        XCTAssertEqual(psd.warnings, [])
        var doc = Rig()
        doc.width = psd.width
        doc.height = psd.height
        doc.layers = psd.layers.map { art in
            let mesh = Mesh.generate(rgba: art.rgba, width: art.width, height: art.height,
                                     x: art.x, y: art.y, step: 24)
            XCTAssertFalse(mesh.indices.isEmpty)
            var layer = Layer(name: art.name, rgba: art.rgba, width: art.width, height: art.height, mesh: mesh)
            layer.opacity = art.opacity
            layer.visible = art.visible
            return layer
        }
        return doc
    }

    func testOrbit() throws {
        var doc = try load("Orbit")
        XCTAssertEqual(doc.layers.map(\.name), ["Planet", "Ring", "Satellite"])
        let spin = Parameter(name: "Revolution")
        doc.parameters.append(spin)
        let d = Deformer(name: "Orbit", pivot: .init(x: 192, y: 224), width: 384, height: 448)
        doc.deformers.append(d)
        XCTAssertTrue(doc.reparent(object: doc.layers[2].id, to: d.id))
        doc.setPose(object: d.id, parameter: spin.id, value: 1, angle: 180)
        doc.parameters[0].value = 1
        let posed = doc.evaluated()
        XCTAssertEqual(doc.layers[0].mesh, posed[0].mesh)
        let a = doc.layers[2].mesh.vertices[0], b = posed[2].mesh.vertices[0]
        XCTAssertEqual(a.x+b.x, 384, accuracy: 0.001)
        XCTAssertEqual(a.y+b.y, 448, accuracy: 0.001)
    }

    func testNova() throws {
        var doc = try load("Nova")
        XCTAssertEqual(doc.layers.count, 19)
        let neck = Deformer(name: "Tilt", pivot: .init(x: 192, y: 298), width: 330, height: 340)
        let head = Deformer(name: "Turn", pivot: .init(x: 192, y: 192), width: 320, height: 300)
        let hair = Deformer(name: "Swing", pivot: .init(x: 305, y: 210), width: 128, height: 336)
        doc.deformers = [neck, head, hair]
        XCTAssertTrue(doc.reparent(object: head.id, to: neck.id))
        XCTAssertTrue(doc.reparent(object: hair.id, to: head.id))
        let x = Parameter(name: "ParamAngleX"), y = Parameter(name: "ParamAngleY")
        let z = Parameter(name: "ParamAngleZ"), look = Parameter(name: "ParamEyeBallX")
        let sway = Parameter(name: "HairSwing")
        var blink = Parameter(name: "Blink"), mouth = Parameter(name: "ParamMouthOpenY")
        blink.min = 0
        mouth.min = 0
        doc.parameters = [x,y,z,look,blink,mouth,sway]
        for layer in doc.layers where !["Torso", "Neck"].contains(layer.name) {
            XCTAssertTrue(doc.reparent(object: layer.id, to: layer.name == "Hair tail" ? hair.id : head.id))
            let vertices = layer.mesh.vertices
            if layer.name.hasPrefix("Pupil") {
                for s in [-1.0, 1] {
                    doc.setPose(object: layer.id, parameter: look.id, value: s, translation: .init(x: 9*s, y: 0))
                }
            }
            if layer.name.hasPrefix("Eye") || layer.name.hasPrefix("Pupil") {
                doc.setPose(object: layer.id, parameter: blink.id, value: 1,
                            offsets: vertices.map { Point(x: 0, y: (211-$0.y)*0.96) }, opacity: -1)
            } else if layer.name.hasPrefix("Lid") {
                doc.setPose(object: layer.id, parameter: blink.id, value: 1,
                            offsets: vertices.map { p in
                                let distance = abs(abs(p.x-192)-49)
                                return Point(x: 0, y: 36 * max(0, 1-distance*distance/900))
                            })
            } else if ["Mouth", "Tongue"].contains(layer.name) {
                doc.setPose(object: layer.id, parameter: mouth.id, value: 1,
                            offsets: vertices.map { Point(x: (192-$0.x)*0.25, y: ($0.y-266)*1.6) })
            }
        }
        for s in [-1.0, 1] {
            doc.setPose(object: neck.id, parameter: z.id, value: s, angle: s*6)
            doc.setPose(object: hair.id, parameter: sway.id, value: s, angle: -s*9)
            doc.setPose(object: head.id, parameter: x.id, value: s,
                        offsets: [0,6,0,0,22,0,0,5,0].map { Point(x: $0*s, y: 0) })
            doc.setPose(object: head.id, parameter: y.id, value: s,
                        offsets: [0,0,0,2,16,2,0,2,0].map { Point(x: 0, y: $0*s) })
            for t in [-1.0, 1] {
                doc.setCorner(object: head.id, x: x.id, y: y.id, xValue: s, yValue: t,
                              translation: Point(x: -3*s, y: -2*t))
            }
        }
        doc.physics.append(Spring(input: z.id, output: sway.id, frequency: 1.6, damping: 0.35))
        doc.duration = 3
        doc.fps = 20
        func track(_ p: Parameter, _ keys: [(Double,Double)]) {
            for (time, value) in keys { doc.setKey(parameter: p.id, time: time, value: value) }
            if let i = doc.parameters.firstIndex(where: { $0.id == p.id }) {
                for j in doc.parameters[i].keys.indices { doc.parameters[i].keys[j].curve = .easeInOut }
            }
        }
        track(x, [(0,0),(0.75,-1),(1.6,1),(2.1,1),(3,0)])
        track(y, [(0,0),(0.75,1),(1.6,-1),(2.4,0.6),(3,0)])
        track(z, [(0,0),(0.75,-1),(1.7,1),(2.5,-0.15),(3,0)])
        track(look, [(0,0),(0.35,-1),(1,-1),(1.3,1),(2,1),(2.5,0)])
        track(blink, [(0,0),(0.9,0),(1,1),(1.12,0),(2.3,0),(2.4,1),(2.55,0)])
        track(mouth, [(0,0),(0.75,1),(1,0),(1.6,0.75),(2,0),(2.3,1),(2.5,0)])
        let output = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: output) }
        try ProjectFile.save(doc, to: output)
        let original = doc.evaluated(time: 0.75)
        doc = Rig()
        doc = try ProjectFile.load(output)
        XCTAssertEqual(original.map(\.mesh), doc.evaluated(time: 0.75).map(\.mesh))
        XCTAssertNotEqual(original.map(\.mesh), doc.evaluated(time: 0).map(\.mesh))
        XCTAssertEqual(doc.evaluated(time: 1).first { $0.name == "Pupil L" }?.opacity, 0)
        var still = doc
        still.physics = []
        XCTAssertNotEqual(still.evaluated(time: 0.75)[1].mesh, original[1].mesh)
        var history = History()
        history.checkpoint(doc)
        doc.setKey(parameter: blink.id, time: 1, value: 0)
        XCTAssertEqual(doc.evaluated(time: 1).first { $0.name == "Eye R" }?.opacity, 1)
        doc = history.undo(doc)
        XCTAssertEqual(doc.evaluated(time: 1).first { $0.name == "Eye R" }?.opacity, 0)
        let redone = history.redo(doc)
        XCTAssertEqual(redone.evaluated(time: 1).first { $0.name == "Eye R" }?.opacity, 1)
        if let path = ProcessInfo.processInfo.environment["NOVA_OUTPUT"] {
            try ProjectFile.save(doc, to: URL(fileURLWithPath: path))
        }
    }
}
