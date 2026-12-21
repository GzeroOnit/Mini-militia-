#if os(iOS) && !SWIFT_PACKAGE
import XCTest
import UIKit
import Metal
import ImageIO
import RigCore

final class CaptureTests: XCTestCase {
    private func fill(_ r: UInt8, _ g: UInt8, _ alpha: UInt8) -> Layer {
        let data = Data(Array(repeating:[r,g,0,alpha],count:64).flatMap { $0 })
        let mesh = Mesh.generate(rgba:data,width:8,height:8,x:0,y:0,step:8)
        return Layer(name:"Tile",rgba:data,width:8,height:8,mesh:mesh)
    }

    private func pixel(_ rig:Rig) throws -> [UInt8] {
        let file = try RigSurface.export(rig:rig,animated:false)
        defer { try? FileManager.default.removeItem(at:file) }
        let src = try XCTUnwrap(CGImageSourceCreateWithURL(file as CFURL,nil))
        XCTAssertEqual(CGImageSourceGetType(src) as String?, "public.png")
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(src,0,nil))
        XCTAssertEqual(image.width,8)
        var bytes = [UInt8](repeating:0,count:4)
        try bytes.withUnsafeMutableBytes { raw in
            let ctx = try XCTUnwrap(CGContext(data:raw.baseAddress,width:1,height:1,bitsPerComponent:8,bytesPerRow:4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue))
            ctx.draw(image,in:CGRect(x:0,y:0,width:1,height:1))
        }
        return bytes
    }

    func testMetalMaskAlphaOrderAndGIF() throws {
        guard MTLCreateSystemDefaultDevice() != nil else { throw XCTSkip("Metal unavailable") }
        var doc = Rig()
        doc.width = 8; doc.height = 8
        var mask = fill(0,255,64)
        mask.visible = false
        var tile = fill(255,0,255)
        tile.mask = mask.id
        doc.layers = [mask,tile]
        let masked = try pixel(doc)
        XCTAssertEqual(Double(masked[3]),64,accuracy:2)
        doc.layers[1].invertedMask = true
        let inverted = try pixel(doc)
        XCTAssertEqual(Double(inverted[3]),191,accuracy:2)
        tile.mask = nil
        doc.layers = [tile,fill(0,255,255)]
        XCTAssertEqual(try pixel(doc),[0,255,0,255])
        doc.layers.reverse()
        XCTAssertEqual(try pixel(doc),[255,0,0,255])
        let p = Parameter(name:"Visibility")
        doc.parameters = [p]
        doc.setPose(object:tile.id,parameter:p.id,value:1,opacity:-1)
        doc.duration = 1; doc.fps = 2
        doc.setKey(parameter:p.id,time:0,value:0)
        doc.setKey(parameter:p.id,time:0.5,value:1)
        let gif = try RigSurface.export(rig:doc,animated:true)
        defer { try? FileManager.default.removeItem(at:gif) }
        let src = try XCTUnwrap(CGImageSourceCreateWithURL(gif as CFURL,nil))
        XCTAssertEqual(CGImageSourceGetCount(src),2)
        XCTAssertNotNil(CGImageSourceCreateImageAtIndex(src,1,nil))
    }
}
#endif
