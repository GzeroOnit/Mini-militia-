import Foundation

/// Exchange parameter values, not rig geometry. Names are the external IDs.
public enum Interchange {
    public enum Issue: LocalizedError {
        case names, empty, unsupported
        public var errorDescription: String? {
            switch self {
            case .names: return "Assign each parameter a unique, nonempty external name."
            case .empty: return "No parameters or animation keys to export."
            case .unsupported: return "This file includes invalid or unmapped expression parameters."
            }
        }
    }
    private static func check(_ rig: Rig) throws {
        try rig.validate()
        guard !rig.parameters.isEmpty else { throw Issue.empty }
        let names = rig.parameters.map(\.name)
        guard !names.contains(""), Set(names).count == names.count else { throw Issue.names }
    }
    public static func expression(_ rig: Rig) throws -> Data {
        try check(rig)
        let params: [[String:Any]] = rig.parameters.map { ["Id":$0.name,"Value":$0.value,"Blend":"Overwrite"] }
        return try JSONSerialization.data(withJSONObject:["Type":"Live2D Expression","Version":3,"Parameters":params],options:.sortedKeys)
    }
    public static func applying(_ data: Data, to rig: Rig) throws -> Rig {
        try check(rig)
        struct Expression: Decodable {
            struct Entry: Decodable { let Id:String; let Value:Double; let Blend:String? }
            let `Type`:String
            let Version:Int?
            let Parameters:[Entry]
        }
        let file = try JSONDecoder().decode(Expression.self,from:data)
        guard file.Type == "Live2D Expression", file.Version ?? 3 == 3 else { throw Issue.unsupported }
        var copy = rig
        for e in file.Parameters {
            guard let i = copy.parameters.firstIndex(where:{$0.name == e.Id}) else { throw Issue.unsupported }
            let p = copy.parameters[i]
            let value: Double
            switch e.Blend ?? "Add" {
            case "Overwrite": value = e.Value
            case "Add": value = p.value + e.Value
            case "Multiply": value = p.value * e.Value
            default: throw Issue.unsupported
            }
            copy.parameters[i].value = min(p.max,max(p.min,value))
        }
        return copy
    }
    public static func motion(_ rig: Rig) throws -> Data {
        try check(rig)
        var curves = [[String:Any]]()
        var segments = 0, points = 0
        for p in rig.parameters where !p.keys.isEmpty {
            var keys = p.keys
            guard let first = keys.first,let last = keys.last, first.time >= 0, last.time <= rig.duration else { throw Issue.unsupported }
            if first.time > 0 { keys.insert(Key(time:0,value:first.value),at:0) }
            if last.time < rig.duration { keys.append(Key(time:rig.duration,value:last.value)) }
            var stream: [Double] = [0,first.value]
            points += 1
            for (a,b) in zip(keys,keys.dropFirst()) {
                switch a.curve {
                case .linear: stream.append(0)
                case .step: stream.append(2)
                default:
                    let dt = (b.time-a.time)/3, dv = b.value-a.value
                    let controls: (Double, Double)
                    switch a.curve {
                    case .easeIn: controls = (0,1.0/3)
                    case .easeOut: controls = (2.0/3,1)
                    case .easeInOut: controls = (0,1)
                    default: controls = (a.c1,a.c2)
                    }
                    stream += [1,a.time+dt,a.value+controls.0*dv,b.time-dt,a.value+controls.1*dv]
                    points += 2
                }
                stream += [b.time,b.value]
                segments += 1; points += 1
            }
            curves.append(["Target":"Parameter","Id":p.name,"Segments":stream])
        }
        guard !curves.isEmpty else { throw Issue.empty }
        let meta: [String:Any] = ["Duration":rig.duration,"Fps":rig.fps,"Loop":false,
            "AreBeziersRestricted":true,"CurveCount":curves.count,"TotalSegmentCount":segments,
            "TotalPointCount":points,"UserDataCount":0,"TotalUserDataSize":0]
        return try JSONSerialization.data(withJSONObject:["Version":3,"Meta":meta,"Curves":curves],options:.sortedKeys)
    }
}
