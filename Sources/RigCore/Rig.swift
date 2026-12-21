import Foundation

public struct Layer: Identifiable, Codable, Sendable {
    public var id = UUID()
    public var name: String
    public var rgba: Data
    public var width, height: Int
    public var mesh: Mesh
    public var visible = true
    public var locked = false
    public var opacity = 1.0
    public var parent, mask: UUID?
    public var invertedMask = false

    public init(name: String, rgba: Data, width: Int, height: Int, mesh: Mesh) {
        self.name = name
        self.rgba = rgba
        self.width = width
        self.height = height
        self.mesh = mesh
    }
}

public enum Curve: String, CaseIterable, Codable, Sendable {
    case linear, step, easeIn, easeOut, easeInOut, bezier
}

public struct Key: Identifiable, Codable, Sendable {
    public var id = UUID()
    public var time, value: Double
    public var curve: Curve
    /// Cubic controls in value space. Time controls are at 1/3 and 2/3.
    public var c1 = 0.0, c2 = 1.0

    public init(time: Double, value: Double, curve: Curve = .linear) {
        self.time = time
        self.value = value
        self.curve = curve
    }

    fileprivate func sample(to end: Key, at t: Double) -> Double {
        guard t > time else { return value }
        guard t < end.time else { return end.value }
        let u = (t - time) / (end.time - time)
        let v = 1 - u
        let f: Double
        switch curve {
        case .linear: f = u
        case .step: f = 0
        case .easeIn: f = u*u
        case .easeOut: f = 1 - v*v
        case .easeInOut: f = u*u*(3 - 2*u)
        case .bezier: f = 3*v*v*u*c1 + 3*v*u*u*c2 + u*u*u
        }
        return value + (end.value - value)*f
    }
}

public struct Parameter: Identifiable, Codable, Sendable {
    public var id = UUID()
    public var name: String
    public var min = -1.0, max = 1.0, value = 0.0, defaultValue = 0.0
    public var keys: [Key] = []

    public init(name: String) { self.name = name }

    fileprivate func clamp(_ x: Double) -> Double {
        Swift.max(min, Swift.min(max, x))
    }

    public func sample(time: Double?) -> Double {
        guard let t = time, let first = keys.first else { return clamp(value) }
        // Binary search the first key strictly after the requested sample.
        var low = 0, high = keys.count
        while low < high {
            let mid = (low + high) / 2
            if keys[mid].time <= t { low = mid + 1 } else { high = mid }
        }
        if low == 0 { return clamp(first.value) }
        let start = keys[low - 1]
        return clamp(low == keys.count ? start.value : start.sample(to: keys[low], at: t))
    }
}

public struct Deformer: Identifiable, Codable, Sendable {
    public var id = UUID()
    public var name: String
    public var pivot: Point
    public var width, height: Double
    public var divisions: Int
    public var offsets: [Point]
    public var angle = 0.0, scale = 1.0
    public var translation = Point(x: 0, y: 0)
    public var parent: UUID?

    public init(name: String, pivot: Point, width: Double, height: Double, divisions: Int = 2) {
        self.name = name
        self.pivot = pivot
        self.width = max(0.001, width)
        self.height = max(0.001, height)
        self.divisions = max(1, min(64, divisions))
        offsets = Array(repeating: .zeroOffset, count: (self.divisions + 1) * (self.divisions + 1))
    }

    public func controlPoint(_ i: Int) -> Point {
        guard (1...64).contains(divisions), offsets.indices.contains(i) else { return pivot }
        let x = Double(i % (divisions + 1)) / Double(divisions)
        let y = Double(i / (divisions + 1)) / Double(divisions)
        return Point(x: pivot.x + (x - 0.5)*width, y: pivot.y + (y - 0.5)*height)
            .addingOffset(offsets[i])
    }

    /// Tensor Catmull-Rom interpolation of displacements with linear ghost
    /// samples. A constant or affine displacement stays exact inside the cage.
    fileprivate func warp(_ p: Point) -> Point {
        let n = divisions
        guard (1...64).contains(n), width > 0, height > 0,
              offsets.count == (n+1)*(n+1) else { return p }
        func coordinate(_ d: Double, _ span: Double) -> Double {
            max(0, min(Double(n), (d / span + 0.5) * Double(n)))
        }
        let u = coordinate(p.x - pivot.x, width), v = coordinate(p.y - pivot.y, height)
        let x = min(n-1, Int(u)), y = min(n-1, Int(v))
        func interpolate(_ t: Double, _ i: Int, _ at: (Int) -> Point) -> Point {
            let a = at(i), b = at(i+1)
            let l = i > 0 ? at(i-1) : a.scaledOffset(2).addingOffset(b, -1)
            let r = i+1 < n ? at(i+2) : b.scaledOffset(2).addingOffset(a, -1)
            let f = t*t*(3 - 2*t)
            let s = 0.5*t*(1-t)
            return a.scaledOffset(1-f).addingOffset(b, f)
                .addingOffset(b.addingOffset(l, -1), s*(1-t))
                .addingOffset(r.addingOffset(a, -1), -s*t)
        }
        let delta = interpolate(v - Double(y), y) { row in
            interpolate(u - Double(x), x) { col in offsets[row*(n+1) + col] }
        }
        return p.addingOffset(delta)
    }
}

private extension Point {
    static var zeroOffset: Point { Point(x: 0, y: 0) }
    func addingOffset(_ q: Point, _ factor: Double = 1) -> Point {
        Point(x: x + q.x*factor, y: y + q.y*factor)
    }
    func scaledOffset(_ factor: Double) -> Point { Point(x: x*factor, y: y*factor) }
}

public struct Pose: Identifiable, Codable, Sendable {
    public var id = UUID()
    public var object, parameter: UUID
    public var value: Double
    public var offsets: [Point]
    public var angle: Double
    public var translation: Point
    public var opacity: Double
    public var secondParameter: UUID?
    public var secondValue = 0.0

    public init(object: UUID, parameter: UUID, value: Double, offsets: [Point] = [],
                angle: Double = 0, translation: Point = Point(x: 0, y: 0), opacity: Double = 0) {
        self.object = object
        self.parameter = parameter
        self.value = value
        self.offsets = offsets
        self.angle = angle
        self.translation = translation
        self.opacity = opacity
    }
}

public struct Spring: Identifiable, Codable, Sendable {
    public var id = UUID()
    public var input, output: UUID
    public var frequency, damping, gain: Double

    public init(input: UUID, output: UUID, frequency: Double = 2,
                damping: Double = 0.45, gain: Double = 1) {
        self.input = input
        self.output = output
        self.frequency = frequency
        self.damping = damping
        self.gain = gain
    }
}

public struct Rig: Codable, Sendable {
    public var width = 1024, height = 1024
    public var layers: [Layer] = []
    public var parameters: [Parameter] = []
    public var deformers: [Deformer] = []
    public var poses: [Pose] = []
    public var physics: [Spring] = []
    public var expressions: [ExpressionPreset]?
    public var duration = 3.0, fps = 24.0

    public init() {}

    public mutating func setKey(parameter: UUID, time: Double, value: Double) {
        guard let i = parameters.firstIndex(where: { $0.id == parameter }),
              time.isFinite, value.isFinite else { return }
        let v = parameters[i].clamp(value)
        if let j = parameters[i].keys.firstIndex(where: { abs($0.time - time) < 1e-8 }) {
            parameters[i].keys[j].value = v
        } else {
            parameters[i].keys.append(Key(time: time, value: v))
            parameters[i].keys.sort { $0.time < $1.time }
        }
    }

    @discardableResult
    public mutating func reparent(object: UUID, to parent: UUID?) -> Bool {
        var cursor = parent, visited: Set<UUID> = [object]
        while let id = cursor {
            guard visited.insert(id).inserted,
                  let d = deformers.first(where: { $0.id == id }) else { return false }
            cursor = d.parent
        }
        if let i = layers.firstIndex(where: { $0.id == object }) {
            layers[i].parent = parent
        } else if let i = deformers.firstIndex(where: { $0.id == object }) {
            deformers[i].parent = parent
        } else { return false }
        return true
    }

    public mutating func setPose(object: UUID, parameter: UUID, value: Double,
                                 offsets: [Point] = [], angle: Double = 0,
                                 translation: Point = Point(x: 0, y: 0), opacity: Double = 0) {
        store(Pose(object: object, parameter: parameter, value: value, offsets: offsets,
                   angle: angle, translation: translation, opacity: opacity))
    }

    public mutating func setCorner(object: UUID, x: UUID, y: UUID,
                                   xValue: Double, yValue: Double, offsets: [Point] = [],
                                   angle: Double = 0, translation: Point = Point(x: 0, y: 0)) {
        guard x != y else { return }
        var p = Pose(object: object, parameter: x, value: xValue, offsets: offsets,
                     angle: angle, translation: translation)
        p.secondParameter = y
        p.secondValue = yValue
        store(p)
    }

    private mutating func store(_ pose: Pose) {
        if let index = poses.firstIndex(where: {
            $0.object == pose.object && $0.parameter == pose.parameter &&
            abs($0.value - pose.value) < 1e-8 && $0.secondParameter == pose.secondParameter &&
            abs($0.secondValue - pose.secondValue) < 1e-8
        }) {
            var updated = pose
            updated.id = poses[index].id
            poses[index] = updated
        } else { poses.append(pose) }
    }

    /// Adjacent keys supply piecewise linear weights. The default is an
    /// implicit neutral sample unless an artist explicitly keys it.
    private func weights(_ keys: [Pose], _ value: Double, _ zero: Double) -> [(Pose, Double)] {
        var low: Pose?, high: Pose?
        for key in keys {
            if key.value == value { return [(key, 1)] }
            if key.value < value && key.value > (low?.value ?? -.infinity) { low = key }
            if key.value > value, key.value < (high?.value ?? .infinity) { high = key }
        }
        if value == zero { return [] }
        if value > zero, let a = low, a.value < zero { low = nil }
        if value < zero, let b = high, b.value > zero { high = nil }
        if let a = low, let b = high {
            let t = (value - a.value)/(b.value - a.value)
            return [(a, 1-t), (b, t)]
        }
        if let key = low ?? high {
            if key.value == zero { return [(key, 1)] }
            return [(key, min(1, max(0, (value - zero)/(key.value - zero))))]
        }
        return []
    }

    public func pose(object: UUID, parameter: UUID, value: Double) -> Pose {
        let n = layers.first(where: { $0.id == object })?.mesh.vertices.count ??
            deformers.first(where: { $0.id == object })?.offsets.count ?? 0
        var output = Pose(object: object, parameter: parameter, value: value,
                          offsets: Array(repeating: .zeroOffset, count: n))
        let keys = poses.filter { $0.object == object && $0.parameter == parameter && $0.secondParameter == nil }
        let zero = parameters.first(where: { $0.id == parameter })?.defaultValue ?? 0
        for (pose, w) in weights(keys, value, zero) { output.accumulate(pose, w) }
        return output
    }

    public func values(time: Double?) -> [UUID: Double] {
        var values = [UUID: Double]()
        for p in parameters { values[p.id] = p.sample(time: time) }
        guard let t = time, t.isFinite, t > 0, !physics.isEmpty else { return values }
        // Fixed 120 Hz replay makes offline seeks independent of display cadence.
        let steps = Int(min(600, t)*120)
        for spring in physics {
            guard let input = parameters.first(where: { $0.id == spring.input }),
                  let output = parameters.first(where: { $0.id == spring.output }) else { continue }
            let omega = min(10, max(0.05, spring.frequency))*2*Double.pi
            let drag = 2*omega*min(2, max(0.01, spring.damping))
            let gain = min(1000, max(-1000, spring.gain))
            // The semi-implicit step is stable for (ωh)² + 2h·drag < 4.
            // Keep 120 Hz sample times and subdivide stiff springs only.
            let substeps = max(1, Int(ceil(drag/120)))
            let dt = 1/(120*Double(substeps))
            var displacement = 0.0, velocity = 0.0
            for step in 0..<steps {
                let target = (input.sample(time: Double(step)/120) - input.defaultValue)*gain
                for _ in 0..<substeps {
                    velocity += ((target - displacement)*omega*omega - drag*velocity)*dt
                    displacement += velocity*dt
                }
            }
            values[output.id] = output.clamp((values[output.id] ?? output.defaultValue) + displacement)
        }
        return values
    }

    private func deltas(_ values: [UUID: Double]) -> [UUID: Pose] {
        let grouped = Dictionary(grouping: poses, by: { $0.object })
        var result = [UUID: Pose]()
        for (id, forms) in grouped {
            guard var delta = forms.first else { continue }
            delta.translation = .zeroOffset
            delta.angle = 0
            delta.opacity = 0
            delta.offsets = Array(repeating: .zeroOffset, count: forms.map { $0.offsets.count }.max() ?? 0)
            let axes = Dictionary(grouping: forms.filter { $0.secondParameter == nil }, by: { $0.parameter })
            for p in parameters {
                guard let axis = axes[p.id], let v = values[p.id] else { continue }
                for (pose, weight) in weights(axis, v, p.defaultValue) { delta.accumulate(pose, weight) }
            }
            func factor(_ id: UUID, _ end: Double) -> Double {
                guard let p = parameters.first(where: { $0.id == id }), let v = values[id],
                      end != p.defaultValue else { return 0 }
                return min(1, max(0, (v - p.defaultValue)/(end - p.defaultValue)))
            }
            for pose in forms {
                guard let second = pose.secondParameter else { continue }
                delta.accumulate(pose, factor(pose.parameter, pose.value)*factor(second, pose.secondValue))
            }
            result[id] = delta
        }
        return result
    }

    private func cages(_ deltas: [UUID: Pose]) -> [UUID: Deformer] {
        var result = [UUID: Deformer]()
        for var d in deformers {
            if let pose = deltas[d.id] {
                d.angle += pose.angle
                d.translation = d.translation.addingOffset(pose.translation)
                for i in 0..<min(d.offsets.count, pose.offsets.count) {
                    d.offsets[i] = d.offsets[i].addingOffset(pose.offsets[i])
                }
            }
            result[d.id] = d
        }
        return result
    }

    private func apply(_ points: inout [Point], _ parent: UUID?, _ cages: [UUID: Deformer]) {
        var cursor = parent, visited = Set<UUID>()
        while let id = cursor, visited.insert(id).inserted, let cage = cages[id] {
            let warp = cage.offsets.contains { $0.x != 0 || $0.y != 0 }
            let transform = cage.transform()
            for i in points.indices {
                points[i] = transform(warp ? cage.warp(points[i]) : points[i])
            }
            cursor = cage.parent
        }
    }

    public func controls(_ id: UUID) -> [Point] {
        let active = cages(deltas(values(time: nil)))
        guard let d = active[id] else { return [] }
        let transform = d.transform()
        var points = d.offsets.indices.map { transform(d.controlPoint($0)) }
        apply(&points, d.parent, active)
        return points
    }

    public func evaluated(time: Double? = nil) -> [Layer] {
        let changes = deltas(values(time: time))
        let active = cages(changes)
        return layers.map { source in
            var layer = source
            if let delta = changes[source.id] {
                layer.opacity = min(1, max(0, layer.opacity + delta.opacity))
                var center = Point.zeroOffset
                if delta.angle != 0, !source.mesh.vertices.isEmpty {
                    for point in source.mesh.vertices { center = center.addingOffset(point) }
                    center = center.scaledOffset(1/Double(source.mesh.vertices.count))
                }
                let radians = delta.angle*Double.pi/180
                let c = cos(radians), s = sin(radians)
                for i in layer.mesh.vertices.indices {
                    var p = source.mesh.vertices[i].addingOffset(center, -1)
                    if i < delta.offsets.count { p = p.addingOffset(delta.offsets[i]) }
                    layer.mesh.vertices[i] = Point(x: p.x*c - p.y*s, y: p.x*s + p.y*c)
                        .addingOffset(center).addingOffset(delta.translation)
                }
            }
            apply(&layer.mesh.vertices, source.parent, active)
            return layer
        }
    }
}

private extension Pose {
    mutating func accumulate(_ pose: Pose, _ w: Double) {
        angle += pose.angle*w
        opacity += pose.opacity*w
        translation = translation.addingOffset(pose.translation, w)
        for i in 0..<min(offsets.count, pose.offsets.count) {
            offsets[i] = offsets[i].addingOffset(pose.offsets[i], w)
        }
    }
}

private extension Deformer {
    func transform() -> (Point) -> Point {
        let radians = angle*Double.pi/180
        let c = cos(radians)*scale, s = sin(radians)*scale
        let origin = pivot.addingOffset(translation)
        return { p in
            let d = p.addingOffset(pivot, -1)
            return Point(x: origin.x + c*d.x - s*d.y, y: origin.y + s*d.x + c*d.y)
        }
    }
}

public struct InvalidRig: LocalizedError, Sendable {
    public let problem: String
    public var errorDescription: String? { problem }
    public init(_ problem: String) { self.problem = problem }
}

public extension Rig {
    /// Validate untrusted documents before allocating any textures or using references.
    func validate() throws {
        let size = 1...16384
        guard size.contains(width), size.contains(height), (1...240).contains(fps),
              duration > 0, duration <= 600 else {
            throw InvalidRig("Canvas or timeline outside supported limits.")
        }
        var ids = Set<UUID>()
        func checkID(_ id: UUID) throws {
            guard ids.insert(id).inserted else { throw InvalidRig("Duplicate identifier in project.") }
        }
        let layerIDs = Set(layers.map(\.id)), parameterIDs = Set(parameters.map(\.id))
        var parents: [UUID: UUID] = [:], counts: [UUID: Int] = [:]
        func bounded(_ p: Point) -> Bool { abs(p.x) <= 1e7 && abs(p.y) <= 1e7 }
        for d in deformers {
            try checkID(d.id)
            guard (1...64).contains(d.divisions), d.offsets.count == (d.divisions+1)*(d.divisions+1),
                  d.width > 0, d.height > 0, bounded(d.pivot), bounded(d.translation),
                  d.offsets.allSatisfy(bounded), abs(d.scale) <= 100, abs(d.angle) <= 1e7 else {
                throw InvalidRig("Invalid control grid in \(d.name).")
            }
            counts[d.id] = d.offsets.count
            parents[d.id] = d.parent
        }
        let cages = Set(counts.keys)
        for (child, parent) in parents {
            var seen: Set<UUID> = [child], cursor: UUID? = parent
            while let id = cursor {
                guard cages.contains(id), seen.insert(id).inserted, seen.count <= 64 else {
                    throw InvalidRig("Invalid, cyclic or excessively deep cage hierarchy.")
                }
                cursor = parents[id]
            }
        }
        for layer in layers {
            try checkID(layer.id)
            guard size.contains(layer.width), size.contains(layer.height),
                  layer.rgba.count == layer.width * layer.height * 4 else {
                throw InvalidRig("Missing or damaged artwork in \(layer.name).")
            }
            guard layer.mesh.isValid, layer.mesh.vertices.allSatisfy(bounded),
                  (0...1).contains(layer.opacity),
                  layer.parent.map(cages.contains) ?? true,
                  layer.mask != layer.id, layer.mask.map(layerIDs.contains) ?? true else {
                throw InvalidRig("Invalid mesh, opacity or binding in \(layer.name).")
            }
            counts[layer.id] = layer.mesh.vertices.count
        }
        for p in parameters {
            try checkID(p.id)
            guard p.min < p.max, p.min >= -1e6, p.max <= 1e6,
                  (p.min...p.max).contains(p.defaultValue), p.value.isFinite else {
                throw InvalidRig("Check limits for \(p.name).")
            }
            var last = -Double.infinity
            for key in p.keys {
                try checkID(key.id)
                guard key.time > last, key.time.isFinite, key.value.isFinite,
                      key.c1.isFinite, key.c2.isFinite else {
                    throw InvalidRig("Invalid key sequence for \(p.name).")
                }
                last = key.time
            }
        }
        for pose in poses {
            try checkID(pose.id)
            guard let count = counts[pose.object],
                  pose.offsets.isEmpty || pose.offsets.count == count,
                  pose.offsets.allSatisfy(bounded), bounded(pose.translation),
                  abs(pose.angle) < 1e7, parameterIDs.contains(pose.parameter),
                  pose.secondParameter.map(parameterIDs.contains) ?? true else {
                throw InvalidRig("A pose no longer matches its geometry or parameter.")
            }
        }
        for preset in expressions ?? [] {
            try checkID(preset.id)
            guard preset.targets.allSatisfy({ parameterIDs.contains($0.key) && $0.value.isFinite }) else {
                throw InvalidRig("Unknown expression parameter.")
            }
        }
        for spring in physics {
            try checkID(spring.id)
            guard parameterIDs.contains(spring.input), parameterIDs.contains(spring.output) else {
                throw InvalidRig("Missing spring input or output.")
            }
        }
    }
}
