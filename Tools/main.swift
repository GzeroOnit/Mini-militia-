import Foundation

// Portable reference player. Coordinates are in canvas pixels, UV in [0,1].
// A per-layer stamp avoids overdraw at shared edges. Sample at pixel centers.
func render(_ rig: Rig, time: Double) throws -> Data {
    let w = rig.width, h = rig.height
    var canvas = Array(repeating: UInt8(0), count: w*h*3)
    for i in 0..<w*h {
        canvas[3*i] = 228
        canvas[3*i+1] = 246
        canvas[3*i+2] = 243
    }
    var stamps = Array(repeating: -1, count: w*h)
    for (ordinal, layer) in rig.evaluated(time: time).enumerated() where layer.visible && layer.opacity > 0 {
        guard layer.mask == nil else { throw PlayerError.maskUnsupported }
        let m = layer.mesh
        let pixels = [UInt8](layer.rgba)
        for i in stride(from: 0, to: m.indices.count, by: 3) {
            let ia = m.indices[i], ib = m.indices[i+1], ic = m.indices[i+2]
            let a = m.vertices[ia], b = m.vertices[ib], c = m.vertices[ic]
            let u = m.uv[ia], v = m.uv[ib], t = m.uv[ic]
            let dx = b.x-a.x, dy = b.y-a.y, ex = c.x-a.x, ey = c.y-a.y
            let det = dx*ey-dy*ex
            guard abs(det) > 1e-9, det.isFinite else { continue }
            let left = Int(max(0, min(a.x,b.x,c.x, Double(w))))
            let right = Int(min(Double(w), ceil(max(a.x,b.x,c.x,0))))
            let top = Int(max(0, min(a.y,b.y,c.y, Double(h))))
            let bottom = Int(min(Double(h), ceil(max(a.y,b.y,c.y,0))))
            for y in top..<bottom {
                for x in left..<right {
                    let k = y*w+x
                    if stamps[k] == ordinal { continue }
                    let px = Double(x)+0.5-a.x, py = Double(y)+0.5-a.y
                    let s = (px*ey-py*ex)/det, r = (py*dx-px*dy)/det
                    guard min(s,r,1-s-r) >= -1e-8 else { continue }
                    stamps[k] = ordinal
                    let tx = u.x + s*(v.x-u.x) + r*(t.x-u.x)
                    let ty = u.y + s*(v.y-u.y) + r*(t.y-u.y)
                    let sx = min(layer.width-1,max(0,Int(tx*Double(layer.width))))
                    let sy = min(layer.height-1,max(0,Int(ty*Double(layer.height))))
                    let j = (sy*layer.width+sx)*4
                    let alpha = Double(pixels[j+3])/255 * layer.opacity
                    for channel in 0..<3 {
                        let old = Double(canvas[3*k+channel])
                        let diff = Double(pixels[j+channel])-old
                        canvas[3*k+channel] = UInt8((old+diff*alpha).rounded())
                    }
                }
            }
        }
    }
    return Data(canvas)
}

enum PlayerError: Error { case maskUnsupported, invalidUsage }
guard CommandLine.arguments.count == 2 else { throw PlayerError.invalidUsage }
let rig = try ProjectFile.load(URL(fileURLWithPath: CommandLine.arguments[1]))
let output = FileHandle.standardOutput
for i in 0..<Int(ceil(rig.duration*rig.fps)) {
    try output.write(contentsOf: render(rig, time: Double(i)/rig.fps))
}
