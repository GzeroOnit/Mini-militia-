import Foundation

// Replicate evaluated objects, including pose keys, with independent IDs.
let model = try ProjectFile.load(URL(fileURLWithPath:"Examples/Nova.rigforge"))
for copies in [1,4,12] {
    var scene = model
    for _ in 1..<copies {
        var map = [UUID:UUID]()
        for id in model.layers.map(\.id) + model.deformers.map(\.id) { map[id] = UUID() }
        for var layer in model.layers {
            layer.id = map[layer.id]!
            layer.parent = layer.parent.flatMap { map[$0] }
            layer.mask = layer.mask.flatMap { map[$0] }
            scene.layers.append(layer)
        }
        for var d in model.deformers {
            d.id = map[d.id]!
            d.parent = d.parent.flatMap { map[$0] }
            scene.deformers.append(d)
        }
        for var pose in model.poses {
            pose.id = UUID()
            pose.object = map[pose.object]!
            scene.poses.append(pose)
        }
    }
    try scene.validate()
    var times = [Double](), checksum = 0.0
    for n in 0..<185 {
        let start = ProcessInfo.processInfo.systemUptime
        let frame = scene.evaluated(time:Double(n%60)/20)
        let end = ProcessInfo.processInfo.systemUptime
        if n >= 5 { times.append((end-start)*1000) }
        for layer in frame { checksum += layer.mesh.vertices.first?.x ?? 0 }
    }
    times.sort()
    print(scene.layers.count,"layers",scene.layers.reduce(0){$0+$1.mesh.vertices.count},"vertices",String(format:"median %.3f ms, p95 %.3f ms, checksum %.3f",times[90],times[170],checksum))
}
