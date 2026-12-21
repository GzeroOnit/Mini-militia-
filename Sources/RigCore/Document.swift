import Foundation

public struct History {
    private var past = [Rig]()
    private var future = [Rig]()
    public init() {}
    public var canUndo: Bool { !past.isEmpty }
    public var canRedo: Bool { !future.isEmpty }
    public mutating func checkpoint(_ rig: Rig) {
        future.removeAll()
        past.append(rig)
        if past.count > 32 { past.removeFirst() }
    }
    public mutating func undo(_ rig: Rig) -> Rig {
        guard let previous = past.popLast() else { return rig }
        future.append(rig)
        return previous
    }
    public mutating func redo(_ rig: Rig) -> Rig {
        guard let next = future.popLast() else { return rig }
        past.append(rig)
        return next
    }
}

public enum ProjectFile {
    public static func backup(_ url: URL) -> URL { url.appendingPathExtension("bak") }
    public static func load(_ url: URL) throws -> Rig {
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        let header = try JSONDecoder().decode(Header.self, from: data)
        guard (header.formatVersion ?? 1) == 1 else { throw CocoaError(.fileReadUnsupportedScheme) }
        let rig = try JSONDecoder().decode(Rig.self, from: data)
        try rig.validate()
        return rig
    }
    private struct Header: Decodable { var formatVersion: Int? }
    public static func save(_ rig: Rig, to url: URL) throws {
        try rig.validate()
        let encoder = JSONEncoder()
        // Transparent and white artwork can contain millions of base64 slashes.
        // JSON does not require escaping those, and older readers accept either form.
        encoder.outputFormatting = .withoutEscapingSlashes
        var data = try encoder.encode(rig)
        data.insert(contentsOf: "\"formatVersion\":1,".utf8, at: 1)
        if FileManager.default.fileExists(atPath: url.path) {
            try Data(contentsOf: url, options: .mappedIfSafe).write(to: backup(url), options: .atomic)
        }
        try data.write(to: url, options: .atomic)
    }
}
