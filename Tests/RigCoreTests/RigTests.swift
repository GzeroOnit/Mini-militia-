import XCTest
import RigCore

final class RigTests: XCTestCase {
    private func project() -> Rig {
        var rig = Rig()
        let points = [Point(x:0,y:0), Point(x:1,y:0), Point(x:0,y:1)]
        let mesh = Mesh(vertices:points, uv:points, indices:[0,1,2])
        rig.layers = [Layer(name:"A",rgba:Data([255,0,0,255]),width:1,height:1,mesh:mesh)]
        rig.parameters = [Parameter(name:"X"), Parameter(name:"Y")]
        return rig
    }

    func testNestedCagesAndCycles() throws {
        var r = project()
        var pivot = Deformer(name:"Roll", pivot:Point(x:0,y:0),width:2,height:2)
        pivot.angle = 90
        pivot.translation = Point(x:3,y:4)
        var warp = Deformer(name:"Grid", pivot:Point(x:0,y:0), width:2,height:2)
        warp.offsets[4] = Point(x:2,y:3)
        r.deformers = [warp,pivot]
        XCTAssertTrue(r.reparent(object:r.layers[0].id,to:warp.id))
        XCTAssertTrue(r.reparent(object:warp.id,to:pivot.id))
        XCTAssertFalse(r.reparent(object:pivot.id,to:warp.id))
        try r.validate()
        let mesh = r.evaluated()[0].mesh
        XCTAssertEqual(mesh.vertices[0].x,0,accuracy:1e-10)
        XCTAssertEqual(mesh.vertices[0].y,6,accuracy:1e-10)
        XCTAssertEqual(mesh.vertices[0],r.controls(warp.id)[4])
        XCTAssertEqual(mesh.uv,r.layers[0].mesh.uv)
        r.deformers[1].parent = warp.id
        XCTAssertThrowsError(try r.validate())
    }

    func testPoseAndCorner() throws {
        var r = project()
        let a = r.parameters[0].id, b = r.parameters[1].id, id = r.layers[0].id
        r.setPose(object:id,parameter:a,value:-1,translation:Point(x:-4,y:0))
        r.setPose(object:id,parameter:a,value:1,translation:Point(x:4,y:0))
        r.setPose(object:id,parameter:a,value:0.5,translation:Point(x:3,y:0))
        r.setPose(object:id,parameter:b,value:1,translation:Point(x:0,y:8))
        r.setCorner(object:id,x:a,y:b,xValue:1,yValue:1,translation:Point(x:8,y:-8))
        XCTAssertEqual(r.evaluated()[0].mesh,r.layers[0].mesh)
        XCTAssertEqual(r.pose(object:id,parameter:a,value:-0.25).translation.x,-1)
        r.parameters[0].value = 0.75
        r.parameters[1].value = 0.5
        XCTAssertEqual(r.evaluated()[0].mesh.vertices[0],Point(x:6.5,y:1))
        r.parameters.reverse()
        r.poses.reverse()
        XCTAssertEqual(r.evaluated()[0].mesh.vertices[0],Point(x:6.5,y:1))
        try r.validate()
    }

    func testCurvesAndKeyReplacement() {
        var r = project()
        let id = r.parameters[0].id
        r.setKey(parameter:id,time:1,value:1)
        r.setKey(parameter:id,time:0,value:-1)
        let original = r.parameters[0].keys[0].id
        r.setKey(parameter:id,time:0,value:0)
        XCTAssertEqual(original,r.parameters[0].keys[0].id)
        XCTAssertEqual(r.parameters[0].keys.count,2)
        let expected: [Curve:Double] = [.step:0,.linear:0.25,.easeIn:0.0625,.easeOut:0.4375,
                                        .easeInOut:0.15625,.bezier:0.15625]
        for (curve,value) in expected {
            r.parameters[0].keys[0].curve = curve
            XCTAssertEqual(r.parameters[0].sample(time:0.25),value,accuracy:1e-8)
            XCTAssertEqual(r.parameters[0].sample(time:1),1)
        }
    }

    func testPhysicsIndependentOfFrameRate() throws {
        var r = project()
        let a = r.parameters[0].id, b = r.parameters[1].id
        r.setKey(parameter:a,time:0,value:0.5)
        r.physics = [Spring(input:a,output:b)]
        let sample = try XCTUnwrap(r.values(time:0.1)[b])
        XCTAssertGreaterThan(sample,0)
        XCTAssertLessThan(sample,0.5)
        r.fps = 60
        XCTAssertEqual(sample,r.values(time:0.1)[b])
        XCTAssertEqual(try XCTUnwrap(r.values(time:3)[b]),0.5,accuracy:0.001)
        r.physics[0].frequency = 10000
        r.physics[0].damping = 10000
        XCTAssertEqual(try XCTUnwrap(r.values(time:5)[b]),0.5,accuracy:0.001)
    }

    func testInvalidDocuments() throws {
        let r = project()
        try r.validate()
        var copy = r
        copy.layers[0].rgba = Data()
        XCTAssertThrowsError(try copy.validate())
        copy = r
        copy.layers[0].mesh.indices[1] = Int.max
        XCTAssertThrowsError(try copy.validate())
        copy = r
        copy.parameters.append(r.parameters[0])
        XCTAssertThrowsError(try copy.validate())
        copy = r
        copy.layers[0].mask = UUID()
        XCTAssertThrowsError(try copy.validate())
        copy = r
        copy.layers[0].width = Int.max
        XCTAssertThrowsError(try copy.validate())
    }

    func testAtomicBackupAndRecovery() throws {
        var rig = project()
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let backup = ProjectFile.backup(file)
        defer {
            try? FileManager.default.removeItem(at:file)
            try? FileManager.default.removeItem(at:backup)
        }
        try ProjectFile.save(rig,to:file)
        rig.layers[0].name = "B"
        try ProjectFile.save(rig,to:file)
        XCTAssertEqual(try ProjectFile.load(file).layers[0].name,"B")
        try Data([0,1,2]).write(to:file)
        XCTAssertThrowsError(try ProjectFile.load(file))
        XCTAssertEqual(try ProjectFile.load(backup).layers[0].name,"A")
    }
}
