import Foundation

// Keep the stress run independent from iPad unit test memory budgets.
let width = 4096
let height = width
var pixels = Data(repeating:255,count:width * height * 4)
pixels.withUnsafeMutableBytes { (raw:UnsafeMutableRawBufferPointer) in
    for y in 1024..<3072 {
        for x in 1024..<3072 { raw[(y*width+x)*4+3] = 0 }
    }
}
let mesh = Mesh.generate(rgba:pixels,width:width,height:height,x:0,y:0,step:4)
precondition(!mesh.indices.isEmpty && mesh.isValid)
precondition(!mesh.vertices.contains { $0.x > 1024 && $0.x < 3072 && $0.y > 1024 && $0.y < 3072 })
var rig = Rig()
rig.width = width; rig.height = height
rig.layers = [Layer(name:"Frame",rgba:pixels,width:width,height:height,mesh:mesh)]
let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".rigforge")
defer { try? FileManager.default.removeItem(at:file) }
try ProjectFile.save(rig,to:file)
let reloaded = try ProjectFile.load(file)
precondition(reloaded.layers[0].rgba == pixels)
precondition(reloaded.layers[0].mesh == mesh)
let size = try file.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0
print("Verified 4096² RGBA, \(mesh.vertices.count) vertices, \(size) saved bytes")
