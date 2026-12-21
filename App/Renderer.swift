import UIKit
import Metal
import QuartzCore
import Accelerate
import ImageIO
import UniformTypeIdentifiers
import RigCore

private enum RenderError: LocalizedError {
    case gpu, memory, geometry(String), format
    var errorDescription: String? {
        switch self {
        case .gpu: return "Metal could not render this frame. Close other apps and try again."
        case .memory: return "Insufficient graphics memory. Try smaller artwork."
        case .geometry(let layer): return "Check the texture, mask and mesh of \(layer)."
        case .format: return "Could not write the image. Check canvas size, duration and available storage."
        }
    }
}

// Shared by the live view and offline rendering. Each instance owns its command
// queue and caches and is used serially. Inputs are straight RGBA in sRGB.
private final class MeshRenderer {
    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private var mask: MTLTexture?
    private struct Asset {
        let source: Data
        let texture: MTLTexture
    }
    private var assets = [UUID: Asset]()
    private struct Topology {
        let indices: [Int]
        let buffer: MTLBuffer
    }
    private var topology = [UUID: Topology]()
    private static let shader = """
    #include <metal_stdlib>
    using namespace metal;
    struct Vertex {
        float4 clip [[position]];
        float2 uv;
        float2 model;
    };
    vertex Vertex project(uint i [[vertex_id]], const device float4 *points [[buffer(0)]],
                          constant float4 *matrix [[buffer(1)]]) {
        float4 v = points[i];
        float3 p = float3(v.xy, 1);
        float2 screen = float2(dot(matrix[0].xyz,p),dot(matrix[1].xyz,p));
        return {float4(screen,0,1),v.zw,v.xy};
    }
    fragment float4 paint(Vertex v [[stage_in]], texture2d<float> art [[texture(0)]],
                          texture2d<float> stencil [[texture(1)]],
                          constant float4 &settings [[buffer(0)]]) {
        if (any(v.model < float2(0)) || any(v.model >= settings.xy)) discard_fragment();
        constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
        float4 c = art.sample(s, v.uv) * settings.z;
        if (settings.w > 0) {
            float a = stencil.read(uint2(v.clip.xy)).a;
            c *= settings.w > 1 ? 1.0f - a : a;
        }
        return c;
    }
    """

    init(device: MTLDevice) throws {
        self.device = device
        guard let queue = device.makeCommandQueue() else { throw RenderError.gpu }
        self.queue = queue
        let library = try device.makeLibrary(source: Self.shader, options: nil)
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "project")
        descriptor.fragmentFunction = library.makeFunction(name: "paint")
        let target = descriptor.colorAttachments[0]!
        target.pixelFormat = .bgra8Unorm
        target.isBlendingEnabled = true
        target.sourceRGBBlendFactor = .one
        target.sourceAlphaBlendFactor = .one
        target.destinationRGBBlendFactor = .oneMinusSourceAlpha
        target.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        pipeline = try device.makeRenderPipelineState(descriptor: descriptor)
    }

    func purge() {
        assets.removeAll()
        topology.removeAll()
        mask = nil
    }

    func output(_ width: Int, _ height: Int) throws -> MTLTexture {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm,
            width: width, height: height, mipmapped: false)
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: descriptor) else { throw RenderError.memory }
        return texture
    }

    private func image(_ item: Layer) throws -> MTLTexture {
        let w = item.width, h = item.height
        guard (1...16384).contains(w), (1...16384).contains(h), item.rgba.count == w*h*4
        else { throw RenderError.geometry(item.name) }
        if let asset = assets[item.id], asset.texture.width == w, asset.texture.height == h,
           asset.source == item.rgba { return asset.texture }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm,
            width: w, height: h, mipmapped: false)
        descriptor.storageMode = .shared
        descriptor.usage = .shaderRead
        guard let texture = device.makeTexture(descriptor: descriptor) else { throw RenderError.memory }
        // Premultiply before bilinear filtering to avoid coloured fringes on transparent edges.
        var pixels = item.rgba
        try pixels.withUnsafeMutableBytes { (bytes: UnsafeMutableRawBufferPointer) in
            guard let base = bytes.baseAddress else { throw RenderError.memory }
            var input = vImage_Buffer(data: base, height: UInt(h), width: UInt(w), rowBytes: 4*w)
            var output = input
            guard vImagePremultiplyData_RGBA8888(&input, &output, 0) == kvImageNoError
            else { throw RenderError.geometry(item.name) }
            texture.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0,
                            withBytes: base, bytesPerRow: w*4)
        }
        assets[item.id] = Asset(source: item.rgba, texture: texture)
        return texture
    }

    private func draw(_ item: Layer, stencil: MTLTexture?, size: CGSize,
                      on encoder: MTLRenderCommandEncoder) throws {
        let mesh = item.mesh
        guard !mesh.indices.isEmpty else { return }
        guard mesh.vertices.count == mesh.uv.count, mesh.indices.count.isMultiple(of: 3),
              mesh.indices.allSatisfy({ mesh.vertices.indices.contains($0) })
        else { throw RenderError.geometry(item.name) }
        let art = try image(item)
        let points = zip(mesh.vertices, mesh.uv).map { p, uv in
            SIMD4<Float>(Float(p.x), Float(p.y), Float(uv.x), Float(uv.y))
        }
        let triangles: MTLBuffer
        if let cached = topology[item.id], cached.indices == mesh.indices {
            triangles = cached.buffer
        } else {
            let indices = mesh.indices.map { UInt32($0) }
            guard let buffer = device.makeBuffer(bytes: indices, length: indices.count * 4)
            else { throw RenderError.memory }
            topology[item.id] = Topology(indices: mesh.indices, buffer: buffer)
            triangles = buffer
        }
        guard let vertices = device.makeBuffer(bytes: points, length: points.count * 16)
        else { throw RenderError.memory }
        var settings = SIMD4<Float>(Float(size.width), Float(size.height),
                                    Float(min(1, max(0, item.opacity))), stencil == nil ? 0 : (item.invertedMask ? 2 : 1))
        encoder.setVertexBuffer(vertices, offset: 0, index: 0)
        encoder.setFragmentTexture(art, index: 0)
        encoder.setFragmentTexture(stencil ?? art, index: 1)
        encoder.setFragmentBytes(&settings, length: 16, index: 0)
        encoder.drawIndexedPrimitives(type: .triangle, indexCount: mesh.indices.count,
                                    indexType: .uint32, indexBuffer: triangles, indexBufferOffset: 0)
    }

    func encode(_ layers: [Layer], size: CGSize, view: CGSize, transform t: CGAffineTransform,
                target: MTLTexture) throws -> MTLCommandBuffer {
        guard let buffer = queue.makeCommandBuffer(), view.width > 0, view.height > 0
        else { throw RenderError.gpu }
        let active = Set(layers.map(\.id))
        topology = topology.filter { active.contains($0.key) }
        assets = assets.filter { active.contains($0.key) }
        let sx = Float(2 / view.width), sy = Float(-2 / view.height)
        let matrix = [
            SIMD4<Float>(Float(t.a)*sx, Float(t.c)*sx, Float(t.tx)*sx-1, 0),
            SIMD4<Float>(Float(t.b)*sy, Float(t.d)*sy, Float(t.ty)*sy+1, 0)
        ]
        func begin(_ surface: MTLTexture, clear: Bool) throws -> MTLRenderCommandEncoder {
            let pass = MTLRenderPassDescriptor()
            let attachment = pass.colorAttachments[0]!
            attachment.texture = surface
            attachment.loadAction = clear ? .clear : .load
            attachment.clearColor = MTLClearColorMake(0, 0, 0, 0)
            attachment.storeAction = .store
            guard let encoder = buffer.makeRenderCommandEncoder(descriptor: pass)
            else { throw RenderError.gpu }
            encoder.setRenderPipelineState(pipeline)
            encoder.setVertexBytes(matrix, length: 32, index: 1)
            return encoder
        }

        var current: MTLRenderCommandEncoder? = try begin(target, clear: true)
        defer { current?.endEncoding() }
        for item in layers where item.visible && item.opacity > 0 {
            var stencil: MTLTexture?
            if let id = item.mask {
                guard let source = layers.first(where: { $0.id == id }), source.id != item.id
                else { throw RenderError.geometry(item.name) }
                if mask?.width != target.width || mask?.height != target.height {
                    mask = try output(target.width, target.height)
                }
                guard let surface = mask else { throw RenderError.memory }
                current?.endEncoding()
                current = nil
                let pass = try begin(surface, clear: true)
                do {
                    defer { pass.endEncoding() }
                    try draw(source, stencil: nil, size: size, on: pass)
                }
                stencil = surface
                current = try begin(target, clear: false)
            }
            guard let pass = current else { throw RenderError.gpu }
            try draw(item, stencil: stencil, size: size, on: pass)
        }
        return buffer
    }

    func capture(_ layers: [Layer], target: MTLTexture, modelSize: CGSize? = nil) throws -> CGImage {
        let w = target.width, h = target.height
        let size = CGSize(width: w, height: h)
        let model = modelSize ?? size
        let scale = CGAffineTransform(scaleX: size.width/model.width, y: size.height/model.height)
        let command = try encode(layers, size: model, view: size, transform: scale, target: target)
        command.commit()
        command.waitUntilCompleted()
        guard command.status == .completed else { throw RenderError.gpu }
        var pixels = Data(count: w*h*4)
        pixels.withUnsafeMutableBytes { (bytes: UnsafeMutableRawBufferPointer) in
            target.getBytes(bytes.baseAddress!, bytesPerRow: w*4,
                            from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        }
        let info = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let provider = CGDataProvider(data: pixels as CFData),
              let color = CGColorSpace(name: CGColorSpace.sRGB),
              let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32,
                bytesPerRow: w*4, space: color, bitmapInfo: CGBitmapInfo(rawValue: info),
                provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { throw RenderError.memory }
        return image
    }
}

final class RigSurface: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var metal: CAMetalLayer { layer as! CAMetalLayer }
    private var renderer: MeshRenderer?
    private let problem = UILabel()
    private var scene: ([Layer], CGSize, CGAffineTransform)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        metal.pixelFormat = .bgra8Unorm
        metal.isOpaque = false
        metal.framebufferOnly = true
        metal.device = MTLCreateSystemDefaultDevice()
        metal.maximumDrawableCount = 2
        metal.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        problem.textAlignment = .center
        problem.textColor = .white
        problem.numberOfLines = 0
        problem.backgroundColor = .black.withAlphaComponent(0.85)
        problem.isHidden = true
        addSubview(problem)
        NotificationCenter.default.addObserver(self, selector: #selector(memoryPressure),
            name: UIApplication.didReceiveMemoryWarningNotification, object: nil)
    }

    required init?(coder: NSCoder) { nil }

    @objc private func memoryPressure() { renderer?.purge() }

    override func layoutSubviews() {
        super.layoutSubviews()
        problem.frame = bounds.insetBy(dx: 12, dy: 12)
        renderScene()
    }

    func display(layers: [Layer], size: CGSize, transform: CGAffineTransform) {
        scene = (layers, size, transform)
        renderScene()
    }

    private func renderScene() {
        guard let (layers, size, t) = scene, !bounds.isEmpty, window != nil else { return }
        do {
            guard let device = metal.device else { throw RenderError.gpu }
            if renderer == nil { renderer = try MeshRenderer(device: device) }
            let pixels = CGSize(width: ceil(bounds.width * contentScaleFactor),
                                height: ceil(bounds.height * contentScaleFactor))
            if metal.drawableSize != pixels { metal.drawableSize = pixels }
            guard let renderer, let drawable = metal.nextDrawable() else { throw RenderError.gpu }
            let command = try renderer.encode(layers, size: size, view: bounds.size,
                                              transform: t, target: drawable.texture)
            command.present(drawable)
            command.commit()
            problem.isHidden = true
        } catch {
            problem.text = error.localizedDescription
            problem.isHidden = false
        }
    }

    nonisolated static func thumbnail(rig: Rig) throws -> CGImage {
        guard let device = MTLCreateSystemDefaultDevice() else { throw RenderError.gpu }
        guard rig.width > 0, rig.height > 0 else { throw RenderError.format }
        let renderer = try MeshRenderer(device: device)
        let size = CGSize(width: rig.width, height: rig.height)
        let ratio = min(1, 256 / max(size.width, size.height))
        let w = max(1, Int((size.width * ratio).rounded()))
        let h = max(1, Int((size.height * ratio).rounded()))
        return try renderer.capture(rig.evaluated(), target: renderer.output(w,h), modelSize: size)
    }

    nonisolated static func export(rig: Rig, animated: Bool) throws -> URL {
        guard let device = MTLCreateSystemDefaultDevice() else { throw RenderError.gpu }
        let renderer = try MeshRenderer(device: device)
        guard (1...8192).contains(rig.width), (1...8192).contains(rig.height),
              rig.width * rig.height <= 16_777_216,
              (1...240).contains(rig.fps), rig.duration.isFinite, rig.duration > 0
        else { throw RenderError.format }
        let fps = min(50, rig.fps)
        let total = animated ? ceil(rig.duration * fps) : 1
        guard (1...10000).contains(total) else { throw RenderError.format }
        let count = Int(total)
        let target = try renderer.output(rig.width, rig.height)
        let type: UTType = animated ? .gif : .png
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("RigForge-\(UUID().uuidString)")
            .appendingPathExtension(animated ? "gif" : "png")
        var complete = false
        defer { if !complete { try? FileManager.default.removeItem(at: url) } }
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString,
                                                                count, nil)
        else { throw RenderError.format }
        if animated {
            CGImageDestinationSetProperties(destination, [
                kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]
            ] as CFDictionary)
        }
        for i in 0..<count {
            try Task.checkCancellation()
            try autoreleasepool {
                let time = Double(i) / fps
                let layers = rig.evaluated(time: animated ? time : nil)
                let frame = try renderer.capture(layers, target: target)
                // Quantize absolute boundaries to GIF centiseconds to prevent cumulative drift.
                let delay = (round(100 * Double(i + 1) / fps) - round(100 * time)) / 100
                let settings = [kCGImagePropertyGIFDictionary: [
                    kCGImagePropertyGIFDelayTime: delay,
                    kCGImagePropertyGIFUnclampedDelayTime: delay
                ]] as CFDictionary
                CGImageDestinationAddImage(destination, frame, animated ? settings : nil)
            }
        }
        guard CGImageDestinationFinalize(destination) else { throw RenderError.format }
        complete = true
        return url
    }
}
