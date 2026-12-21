import Foundation

public struct ExpressionPreset: Codable, Sendable, Identifiable {
    public var id = UUID()
    public var name: String
    public var targets: [UUID:Double]
    public init(name:String,targets:[UUID:Double]) { self.name = name; self.targets = targets }
}

public extension Rig {
    mutating func captureExpression(_ name:String, onlyChanged:Bool = true) {
        let targets = Dictionary(uniqueKeysWithValues: parameters.compactMap { p -> (UUID,Double)? in
            if onlyChanged && p.value == p.defaultValue { return nil }
            return (p.id,p.value)
        })
        var list = expressions ?? []
        if let i = list.firstIndex(where:{$0.name == name}) { list[i].targets = targets }
        else { list.append(ExpressionPreset(name:name,targets:targets)) }
        expressions = list
    }

    /// Interpolate sparse absolute targets against an immutable source pose.
    func applying(_ expression:ExpressionPreset, strength:Double) -> Rig {
        var copy = self
        let weight = max(0,min(1,strength))
        for (i,p) in parameters.enumerated() {
            guard let v = expression.targets[p.id] else { continue }
            copy.parameters[i].value = max(p.min,min(p.max,p.value + weight*(v-p.value)))
        }
        return copy
    }
}
