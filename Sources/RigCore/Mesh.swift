import Foundation

public struct Point: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
}

private func area2(_ a: Point, _ b: Point, _ c: Point) -> Double {
    (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
}

private func mixPoint(_ a: Point, _ b: Point, _ t: Double = 0.5) -> Point {
    Point(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
}

private struct Edge: Hashable {
    let lo, hi: Int
    init(_ a: Int, _ b: Int) { lo = min(a,b); hi = max(a,b) }
}

public struct Mesh: Codable, Equatable, Sendable {
    public var vertices: [Point]
    public var uv: [Point]
    public var indices: [Int]

    public init(vertices: [Point], uv: [Point], indices: [Int]) {
        self.vertices = vertices
        self.uv = uv
        self.indices = indices
    }

    /// Detect occupied half-tiles. Merge opaque interiors, retaining midpoints
    /// beside refined neighbors to avoid T junctions when the rig bends.
    public static func generate(rgba: Data, width: Int, height: Int, x: Int, y: Int, step: Int) -> Mesh {
        var mesh = Mesh(vertices: [], uv: [], indices: [])
        guard width > 0, height > 0, width <= 65536, height <= 65536,
              width * height * 4 == rgba.count, step > 0 else { return mesh }
        var size = min(step, max(width,height))
        // Bound topology independently of source resolution on memory-limited devices.
        while ((width + size - 1) / size) * ((height + size - 1) / size) > 16384 {
            size *= 2
        }
        let columns = (width + size - 1) / size
        let rows = (height + size - 1) / size
        var counts = Array(repeating: 0, count: columns * rows)
        rgba.withUnsafeBytes { (pixels: UnsafeRawBufferPointer) in
            for row in 0..<height {
                let base = (row / size) * columns
                let start = row * width * 4 + 3
                for col in 0..<width where pixels[start + col * 4] != 0 {
                    counts[base + col / size] += 1
                }
            }
        }
        func refined(_ i: Int, _ j: Int) -> Bool {
            guard i >= 0, i < columns, j >= 0, j < rows else { return false }
            let count = counts[j * columns + i]
            let w = min(size, width - size * i)
            let h = min(size, height - size * j)
            return count > 0 && count < w * h
        }
        var lookup: [Int:Int] = [:]
        // Integer half-pixel coordinates keep all shared vertices identical.
        func node(_ u: Int, _ v: Int) -> Int {
            let key = v * (width * 2 + 1) + u
            if let id = lookup[key] { return id }
            let id = mesh.vertices.count
            lookup[key] = id
            let px = Double(u) / 2, py = Double(v) / 2
            mesh.vertices.append(Point(x: Double(x) + px, y: Double(y) + py))
            mesh.uv.append(Point(x: px / Double(width), y: py / Double(height)))
            return id
        }
        func quad(_ l: Int, _ t: Int, _ r: Int, _ b: Int) {
            let a = node(2*l,2*t), c = node(2*r,2*t), d = node(2*r,2*b), e = node(2*l,2*b)
            mesh.indices.append(contentsOf: [a,c,d,a,d,e])
        }
        rgba.withUnsafeBytes { (pixels: UnsafeRawBufferPointer) in
            func occupied(_ l: Int, _ t: Int, _ r: Int, _ b: Int) -> Bool {
                for row in t..<b {
                    for col in l..<r where pixels[(row * width + col) * 4 + 3] != 0 { return true }
                }
                return false
            }
            for j in 0..<rows {
                for i in 0..<columns where counts[j * columns + i] > 0 {
                    let l = i * size, t = j * size
                    let r = min(width, l + size), b = min(height, t + size)
                    let mx = (l + r) / 2, my = (t + b) / 2
                    if refined(i,j) {
                        for (u,v) in [(l,mx),(mx,r)] where u < v {
                            for (s,f) in [(t,my),(my,b)] where s < f && occupied(u,s,v,f) {
                                quad(u,s,v,f)
                            }
                        }
                        continue
                    }
                    let top = mx > l && refined(i,j-1)
                    let right = my > t && refined(i+1,j)
                    let bottom = mx > l && refined(i,j+1)
                    let left = my > t && refined(i-1,j)
                    if !top && !right && !bottom && !left {
                        quad(l,t,r,b)
                        continue
                    }
                    var ring = [node(2*l,2*t)]
                    if top { ring.append(node(2*mx,2*t)) }
                    ring.append(node(2*r,2*t))
                    if right { ring.append(node(2*r,2*my)) }
                    ring.append(node(2*r,2*b))
                    if bottom { ring.append(node(2*mx,2*b)) }
                    ring.append(node(2*l,2*b))
                    if left { ring.append(node(2*l,2*my)) }
                    let center = node(l+r,t+b)
                    for n in ring.indices {
                        mesh.indices.append(contentsOf: [center,ring[n],ring[(n+1)%ring.count]])
                    }
                }
            }
        }
        return mesh
    }

    private var faces: StrideTo<Int> { stride(from: 0, to: indices.count, by: 3) }
    private func triangleArea(_ points: [Point], _ i: Int) -> Double {
        area2(points[indices[i]], points[indices[i+1]], points[indices[i+2]])
    }

    public var isValid: Bool {
        guard vertices.count == uv.count, indices.count % 3 == 0,
              vertices.allSatisfy({ $0.x.isFinite && $0.y.isFinite }),
              uv.allSatisfy({ (0...1).contains($0.x) && (0...1).contains($0.y) }),
              indices.allSatisfy({ vertices.indices.contains($0) }) else { return false }
        return faces.allSatisfy {
            let a = triangleArea(vertices,$0)
            return a.isFinite && abs(a) > 1e-10 && abs(triangleArea(uv,$0)) > 1e-14
        }
    }

    private mutating func apply(_ positions: [Point]) -> Bool {
        guard positions != vertices, isValid,
              positions.allSatisfy({ $0.x.isFinite && $0.y.isFinite }) else { return false }
        for i in faces {
            let a = triangleArea(positions,i)
            guard a.isFinite, abs(a) > 1e-10, a.sign == triangleArea(vertices,i).sign else { return false }
        }
        vertices = positions
        return true
    }

    @discardableResult public mutating func move(_ vertex: Int, to point: Point) -> Bool {
        guard vertices.indices.contains(vertex) else { return false }
        var next = vertices
        next[vertex] = point
        return apply(next)
    }

    @discardableResult public mutating func brush(at center: Point, delta: Point, radius: Double, strength: Double) -> Bool {
        guard radius > 0, (0...1).contains(strength) else { return false }
        return apply(vertices.map { p in
            let t = max(0, 1 - hypot(p.x - center.x, p.y - center.y) / radius)
            let weight = strength * t * t * (3 - 2*t)
            return Point(x: p.x + weight * delta.x, y: p.y + weight * delta.y)
        })
    }

    @discardableResult public mutating func smooth(_ selection: Set<Int>, strength: Double) -> Bool {
        guard isValid, (0...1).contains(strength) else { return false }
        var neighbors: [Int:Set<Int>] = [:]
        for i in faces {
            for k in 0..<3 {
                let a = indices[i+k], b = indices[i+(k+1)%3]
                if selection.contains(a) { neighbors[a,default: []].insert(b) }
                if selection.contains(b) { neighbors[b,default: []].insert(a) }
            }
        }
        var next = vertices
        for (id,others) in neighbors {
            var sum = Point(x: 0, y: 0)
            for n in others.sorted() { sum.x += vertices[n].x; sum.y += vertices[n].y }
            let count = Double(others.count)
            next[id] = mixPoint(vertices[id], Point(x: sum.x/count, y: sum.y/count), strength)
        }
        return apply(next)
    }

    /// Split the containing triangle or both faces of a shared edge, interpolating UVs.
    @discardableResult public mutating func insert(at point: Point) -> Int? {
        guard isValid else { return nil }
        let id = vertices.count
        for i in faces {
            let tri = Array(indices[i...i+2])
            let area = triangleArea(vertices,i)
            let weights = (0..<3).map { k in
                area2(vertices[tri[(k+1)%3]], vertices[tri[(k+2)%3]], point) / area
            }
            guard weights.allSatisfy({ $0 >= -1e-12 && $0 < 1 - 1e-12 }) else { continue }
            var tex = Point(x: 0,y: 0)
            for k in 0..<3 {
                tex.x += weights[k] * uv[tri[k]].x
                tex.y += weights[k] * uv[tri[k]].y
            }
            var next = self
            next.vertices.append(point)
            next.uv.append(Point(x: max(0,min(1,tex.x)), y: max(0,min(1,tex.y))))
            if let k = weights.firstIndex(where: { $0 <= 1e-12 }) {
                let edge = Edge(tri[(k+1)%3],tri[(k+2)%3])
                for j in faces {
                    for m in 0..<3 {
                        let a = indices[j+m], b = indices[j+(m+1)%3], c = indices[j+(m+2)%3]
                        if Edge(a,b) == edge {
                            next.indices[j+(m+1)%3] = id
                            next.indices.append(contentsOf: [id,b,c])
                        }
                    }
                }
            } else {
                next.indices[i+2] = id
                next.indices.append(contentsOf: [tri[1],tri[2],id,tri[2],tri[0],id])
            }
            guard next.isValid else { return nil }
            self = next
            return id
        }
        return nil
    }

    @discardableResult public mutating func subdivide() -> Bool {
        guard isValid, !indices.isEmpty, indices.count <= 375_000 else { return false }
        var next = self
        next.indices = []
        var midpoints: [Edge:Int] = [:]
        func midpoint(_ a: Int, _ b: Int) -> Int {
            let e = Edge(a,b)
            if let n = midpoints[e] { return n }
            let id = next.vertices.count
            next.vertices.append(mixPoint(vertices[a],vertices[b]))
            next.uv.append(mixPoint(uv[a],uv[b]))
            midpoints[e] = id
            return id
        }
        for i in faces {
            let a = indices[i], b = indices[i+1], c = indices[i+2]
            let d = midpoint(a,b), e = midpoint(b,c), f = midpoint(c,a)
            next.indices.append(contentsOf: [a,d,f,d,b,e,f,e,c,d,e,f])
        }
        guard next.isValid else { return false }
        self = next
        return true
    }

    @discardableResult public mutating func flip(_ a: Int, _ b: Int) -> Bool {
        guard isValid, a != b else { return false }
        var across: [Int:(Int,Int)] = [:]
        for i in faces {
            for k in 0..<3 {
                let p = indices[i+k], q = indices[i+(k+1)%3]
                if Edge(p,q) == Edge(a,b) {
                    guard across[p] == nil else { return false }
                    across[p] = (i,indices[i+(k+2)%3])
                }
            }
        }
        guard let (i,c) = across[a], let (j,d) = across[b] else { return false }
        var next = self
        next.indices.replaceSubrange(i...i+2, with: [c,d,b])
        next.indices.replaceSubrange(j...j+2, with: [d,c,a])
        for points in [vertices,uv] {
            for k in [i,j] where next.triangleArea(points,k).sign != triangleArea(points,k).sign { return false }
        }
        guard next.isValid else { return false }
        self = next
        return true
    }

    /// Remove a single closed one-ring. Each ear must be valid in both spaces,
    /// so editing never creates a crossed UV edge on an already posed model.
    @discardableResult public mutating func remove(_ vertex: Int) -> Bool {
        guard vertices.indices.contains(vertex), isValid else { return false }
        var next = self
        next.indices = []
        var links: [Int:Int] = [:]
        var reference: Int?
        for i in faces {
            if let k = indices[i...i+2].firstIndex(of: vertex) {
                let a = indices[i+(k-i+1)%3], b = indices[i+(k-i+2)%3]
                guard links[a] == nil else { return false }
                links[a] = b
                reference = i
            } else {
                next.indices.append(contentsOf: indices[i...i+2])
            }
        }
        guard let i = reference, let start = links.keys.min(), (3...128).contains(links.count) else { return false }
        var ring = [Int]()
        var node = start
        while let other = links.removeValue(forKey: node) {
            ring.append(node)
            node = other
        }
        guard node == start, links.isEmpty else { return false }
        func canClip(_ a: Int, _ b: Int, _ c: Int, _ ps: [Point]) -> Bool {
            let sign = triangleArea(ps,i) > 0 ? 1.0 : -1.0
            guard area2(ps[a],ps[b],ps[c]) * sign > 1e-14 else { return false }
            for d in ring where d != a && d != b && d != c {
                if area2(ps[a],ps[b],ps[d]) * sign >= -1e-14 &&
                    area2(ps[b],ps[c],ps[d]) * sign >= -1e-14 &&
                    area2(ps[c],ps[a],ps[d]) * sign >= -1e-14 { return false }
            }
            return true
        }
        while ring.count >= 3 {
            let oldCount = ring.count
            for k in ring.indices {
                let a = ring[(k + oldCount - 1)%oldCount], b = ring[k], c = ring[(k+1)%oldCount]
                if canClip(a,b,c,vertices) && canClip(a,b,c,uv) {
                    next.indices.append(contentsOf: [a,b,c])
                    ring.remove(at: k)
                    break
                }
            }
            guard ring.count < oldCount else { return false }
        }
        next.vertices.remove(at: vertex)
        next.uv.remove(at: vertex)
        next.indices = next.indices.map { $0 > vertex ? $0 - 1 : $0 }
        guard next.isValid else { return false }
        self = next
        return true
    }

    /// Reflect the geometry while leaving its texture attachments unchanged.
    @discardableResult public mutating func mirror(horizontal: Bool, axis: Double) -> Bool {
        guard isValid, axis.isFinite else { return false }
        var next = self
        next.vertices = vertices.map {
            horizontal ? Point(x: 2*axis - $0.x, y: $0.y) : Point(x: $0.x, y: 2*axis - $0.y)
        }
        guard next.isValid, next != self else { return false }
        self = next
        return true
    }
}
