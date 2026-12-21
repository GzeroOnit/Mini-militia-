import Foundation

/// Straight RGBA8, original top-left canvas coordinates. Group path is outermost first.
public struct PSDPixelLayer: Sendable {
    public let name: String
    public let x, y, width, height: Int
    public let rgba: Data
    public let opacity: Double
    public let visible: Bool
    public let groups: [String]
    public let blendKey: String
    public let sourceID: Int?
}

public struct PSD: Sendable {
    public let width, height: Int
    public let layers: [PSDPixelLayer] // bottom to top
    public let warnings: [String]

    public static func decode(_ data: Data) throws -> PSD {
        try data.withUnsafeBytes { bytes in
            var file = PSDReader(bytes: bytes)
            guard try file.tag() == "8BPS", try file.short() == 1 else {
                throw PSDProblem("Choose a Photoshop PSD file (version 1). PSB is unsupported.")
            }
            try file.skip(6)
            let channels = try file.short(), h = try file.long(), w = try file.long()
            guard (3...56).contains(channels), (1...30000).contains(w), (1...30000).contains(h),
                  try file.short() == 8, try file.short() == 3 else {
                throw PSDProblem("Export a layered 8-bit RGB PSD, up to 30,000 pixels per side.")
            }
            _ = try file.block() // color mode
            _ = try file.block() // image resources
            var section = try file.block()
            guard section.remaining >= 4 else { throw PSDProblem.flat }
            var info = try section.block()
            guard info.remaining >= 2 else { throw PSDProblem.flat }
            let count = abs(try info.signedShort())
            guard count <= 4096 else { throw PSDProblem.large }
            var records = [PSDRecord]()
            var warnings = Set<String>()
            var budget = 32 * 1024 * 1024
            for _ in 0..<count {
                let record = try PSDRecord(&info, warnings: &warnings)
                budget -= record.bounds.area + (record.mask?.area ?? 0)
                guard budget >= 0 else { throw PSDProblem.large }
                records.append(record)
            }
            // Store offsets instead of copying channel payloads. Reading backwards lets us
            // resolve folder visibility and names before decoding their child layers.
            for i in records.indices {
                records[i].offset = info.cursor
                for (_, size) in records[i].channels { try info.skip(size) }
            }
            var folders = [PSDRecord]()
            var layers = [PSDPixelLayer]()
            for record in records.reversed() {
                try Task.checkCancellation()
                switch record.divider {
                case 1, 2:
                    guard folders.count < 128 else { throw PSDProblem.large }
                    folders.append(record)
                    warnings.insert("Groups are imported as individual layers with inherited visibility and opacity.")
                case 3:
                    guard folders.popLast() != nil else { throw PSDProblem.invalid }
                default:
                    guard record.bounds.area > 0 else {
                        warnings.insert("Skipped empty layers.")
                        continue
                    }
                    info.cursor = record.offset
                    let pixels = try record.pixels(&info)
                    let b = record.bounds
                    layers.append(PSDPixelLayer(name: record.name, x: b.x, y: b.y, width: b.w,
                        height: b.h, rgba: pixels,
                        opacity: folders.reduce(record.opacity) { $0 * $1.opacity },
                        visible: record.visible && folders.allSatisfy { $0.visible },
                        groups: folders.map { $0.name }, blendKey: record.blend, sourceID: record.id))
                }
            }
            guard folders.isEmpty else { throw PSDProblem.invalid }
            guard !layers.isEmpty else { throw PSDProblem.flat }
            return PSD(width: w, height: h, layers: layers.reversed(), warnings: warnings.sorted())
        }
    }
}

private struct PSDProblem: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
    static let invalid = PSDProblem("Invalid or truncated PSD layer data.")
    static let flat = PSDProblem("No editable pixel layers found. Export with layers enabled.")
    static let large = PSDProblem("PSD exceeds the layer memory budget. Crop layers or reduce resolution.")
}

private struct PSDReader {
    let bytes: UnsafeRawBufferPointer
    var cursor = 0
    var remaining: Int { bytes.count - cursor }
    mutating func take(_ n: Int) throws -> UnsafeRawBufferPointer {
        guard n >= 0, n <= remaining else { throw PSDProblem.invalid }
        defer { cursor += n }
        return UnsafeRawBufferPointer(rebasing: bytes[cursor..<(cursor + n)])
    }
    mutating func skip(_ n: Int) throws { _ = try take(n) }
    mutating func byte() throws -> Int { Int(try take(1)[0]) }
    mutating func short() throws -> Int { Int(try take(2).loadUnaligned(as: UInt16.self).bigEndian) }
    mutating func long() throws -> Int { Int(try take(4).loadUnaligned(as: UInt32.self).bigEndian) }
    mutating func signedShort() throws -> Int { Int(Int16(truncatingIfNeeded: try short())) }
    mutating func signedLong() throws -> Int { Int(Int32(truncatingIfNeeded: try long())) }
    mutating func tag() throws -> String { String(decoding: try take(4), as: UTF8.self) }
    mutating func block() throws -> PSDReader {
        let n = try long()
        return PSDReader(bytes: try take(n))
    }

    mutating func plane(_ b: PSDRect) throws -> [UInt8] {
        switch try short() {
        case 0:
            return Array(try take(b.area))
        case 1:
            var sizes = PSDReader(bytes: try take(2 * b.h))
            var result = [UInt8]()
            result.reserveCapacity(b.area)
            for y in 0..<b.h {
                var line = PSDReader(bytes: try take(sizes.short()))
                let end = (y + 1) * b.w
                while line.remaining > 0 {
                    let code = try line.byte()
                    if code < 128 {
                        guard result.count + code + 1 <= end else { throw PSDProblem.invalid }
                        result.append(contentsOf: try line.take(code + 1))
                    } else if code > 128 {
                        guard result.count + 257 - code <= end else { throw PSDProblem.invalid }
                        result.append(contentsOf: repeatElement(UInt8(try line.byte()), count: 257 - code))
                    }
                }
                guard result.count == end else { throw PSDProblem.invalid }
            }
            return result
        default: throw PSDProblem("Unsupported channel compression. Re-export with RLE or raw channels.")
        }
    }
}

private struct PSDRect {
    var x, y: Int
    let w, h: Int
    var area: Int { w * h }
    init(_ r: inout PSDReader) throws {
        y = try r.signedLong()
        x = try r.signedLong()
        h = try r.signedLong() - y
        w = try r.signedLong() - x
        guard (0...30000).contains(w), (0...30000).contains(h) else { throw PSDProblem.invalid }
    }
}

private struct PSDRecord {
    let bounds: PSDRect
    var channels = [(Int, Int)]()
    var offset = 0
    var divider = 0
    var id: Int?
    var name: String
    let blend: String
    let opacity: Double
    let visible: Bool
    var mask: PSDRect?
    var maskDefault = 255
    var maskFlags = 0

    init(_ r: inout PSDReader, warnings: inout Set<String>) throws {
        bounds = try PSDRect(&r)
        let count = try r.short()
        guard count <= 56 else { throw PSDProblem.invalid }
        for _ in 0..<count {
            let channel = try r.signedShort(), length = try r.long()
            guard !channels.contains(where: { $0.0 == channel }) else { throw PSDProblem.invalid }
            channels.append((channel, length))
        }
        guard try r.tag() == "8BIM" else { throw PSDProblem.invalid }
        let key = try r.tag()
        blend = key == "mron" ? "norm" : key
        opacity = Double(try r.byte()) / 255
        if try r.byte() != 0 { warnings.insert("PSD clipping groups are unsupported.") }
        visible = try r.byte() & 2 == 0
        try r.skip(1)
        var extra = try r.block()
        var m = try extra.block()
        if m.remaining > 0 {
            var rect = try PSDRect(&m)
            maskDefault = try m.byte()
            maskFlags = try m.byte()
            if maskFlags & 1 != 0 { rect.x += bounds.x; rect.y += bounds.y }
            mask = rect
            warnings.insert("Enabled raster masks are baked into alpha. Mask feather and density are ignored.")
        }
        _ = try extra.block()
        let length = try extra.byte()
        let legacy = try extra.take(length)
        name = String(bytes: legacy, encoding: .macOSRoman) ?? String(decoding: legacy, as: UTF8.self)
        try extra.skip(3 - length % 4)
        while extra.remaining >= 12 {
            let signature = try extra.tag()
            guard signature == "8BIM" || signature == "8B64" else { throw PSDProblem.invalid }
            let tag = try extra.tag()
            var payload = try extra.block()
            switch tag {
            case "luni":
                let n = try payload.long()
                guard n <= 32768 else { throw PSDProblem.large }
                let bytes = try payload.take(n * 2)
                if let value = String(bytes: bytes, encoding: .utf16BigEndian) {
                    name = value.trimmingCharacters(in: .controlCharacters)
                }
            case "lyid": id = try payload.long()
            case "lsct", "lsdk": divider = try payload.long()
            case "lspf", "clbl", "infx", "knko", "lclr", "fxrp", "shmd", "lyvr": break
            default: warnings.insert("Additional PSD content is ignored, including effects and editable non-pixel data.")
            }
            if payload.bytes.count % 2 == 1, extra.remaining > 0, extra.bytes[extra.cursor] == 0 {
                try extra.skip(1)
            }
        }
        if blend != "norm" && blend != "pass" {
            warnings.insert("Layer mixing mode \(blend) may display as normal.")
        }
    }

    func pixels(_ reader: inout PSDReader) throws -> Data {
        guard (0...2).allSatisfy({ c in channels.contains { $0.0 == c } }) else {
            throw PSDProblem("Layer \(name) has no RGB pixel channels. Rasterize it before import.")
        }
        var result = Data(repeating: 255, count: 4 * bounds.area)
        var maskPixels: [UInt8]?
        try result.withUnsafeMutableBytes { (bytes: UnsafeMutableRawBufferPointer) in
            for (channel, length) in channels {
                try Task.checkCancellation()
                var payload = PSDReader(bytes: try reader.take(length))
                if (-1...2).contains(channel) {
                    let plane = try payload.plane(bounds)
                    let component = channel < 0 ? 3 : channel
                    for i in plane.indices { bytes[4 * i + component] = plane[i] }
                } else if channel == -2, let mask, maskFlags & 2 == 0 {
                    maskPixels = try payload.plane(mask)
                }
            }
            if let mask, let maskPixels {
                for y in 0..<bounds.h {
                    let row = y + bounds.y - mask.y
                    for x in 0..<bounds.w {
                        let col = x + bounds.x - mask.x
                        var value = maskDefault
                        if row >= 0 && col >= 0 && row < mask.h && col < mask.w {
                            value = Int(maskPixels[row * mask.w + col])
                        }
                        if maskFlags & 4 != 0 { value = 255 - value }
                        let i = 4 * (y * bounds.w + x) + 3
                        bytes[i] = UInt8((Int(bytes[i]) * value + 127) / 255)
                    }
                }
            }
        }
        return result
    }
}
