import SwiftUI
import RigCore
import UniformTypeIdentifiers

@main
struct RigForgeApp: App {
    var body: some Scene {
        WindowGroup { Editor().preferredColorScheme(.dark).tint(.mintInk) }
    }
}

extension Color {
    static let graphite = Color(white:0.085)
    static let panel = Color(white:0.125)
    static let raised = Color(white:0.18)
    static let mintInk = Color(red:0.26, green:0.86, blue:0.81)
}
struct Tool: View {
    let title: String
    let symbol: String
    var active = false
    let action: () -> Void
    init(_ title:String,_ symbol:String,_ active:Bool = false, action:@escaping ()->Void) {
        self.title = title; self.symbol = symbol; self.active = active; self.action = action
    }
    var body: some View {
        Button(action:action) {
            Image(systemName:symbol).frame(width:44,height:44)
                .foregroundStyle(active ? Color.mintInk : .primary)
                .background(active ? Color.mintInk.opacity(0.13) : .clear)
                .contentShape(Rectangle())
        }.accessibilityLabel(title).help(title).hoverEffect(.highlight)
    }
}
enum Workspace: String, CaseIterable { case model = "Model", animate = "Animate", preview = "Preview" }
enum Mode: String, CaseIterable { case select = "Move", mesh = "Vertex", add = "Insert", brush = "Brush" }

final class Studio: ObservableObject {
    @Published var rig = Rig()
    @Published var audition:ExpressionPreset?
    @Published var weight = 1.0
    @Published var strength = 1.0
    @Published var falloff = 2.0
    @Published var selection: UUID?
    @Published var axis: UUID?
    @Published var workspace = Workspace.model
    @Published var mode = Mode.select
    @Published var history = History()
    @Published var message: String?
    @Published var url: URL?
    @Published var time = 0.0
    @Published var playing = false
    @Published var loop = true
    @Published var paired:UUID?
    @Published var corner = false
    @Published var recording = false { didSet { if !recording { corner = false } } }
    var otherAxis:Parameter? { rig.parameters.first { $0.id == paired && $0.id != axis } }
    func editingPose(_ object:UUID, _ p:Parameter) -> Pose {
        var pose = rig.pose(object:object,parameter:p.id,value:p.value)
        guard corner,let y = otherAxis else { return pose }
        let zeros = Array(repeating:Point(x:0,y:0),count:pose.offsets.count)
        pose = rig.poses.first { $0.object == object && $0.parameter == p.id && $0.secondParameter == y.id && $0.value == p.value && $0.secondValue == y.value } ?? Pose(object:object,parameter:p.id,value:p.value)
        if pose.offsets.isEmpty { pose.offsets = zeros }
        pose.secondParameter = y.id; pose.secondValue = y.value
        return pose
    }
    func write(_ pose:Pose) {
        if let second = pose.secondParameter {
            rig.setCorner(object:pose.object,x:pose.parameter,y:second,xValue:pose.value,yValue:pose.secondValue,offsets:pose.offsets,angle:pose.angle,translation:pose.translation)
        } else {
            rig.setPose(object:pose.object,parameter:pose.parameter,value:pose.value,offsets:pose.offsets,angle:pose.angle,translation:pose.translation,opacity:pose.opacity)
        }
        dirty()
    }
    @Published var radius = 90.0
    @Published var step = 48
    @Published var fit = 0
    @Published var busy = false
    @Published var share: URL?
    @Published var zoom = 1.0
    @Published var status = "Unsaved"
    var layer: Int? { rig.layers.firstIndex { $0.id == selection } }
    var deformer: Int? { rig.deformers.firstIndex { $0.id == selection } }
    var parameter: Int? { rig.parameters.firstIndex { $0.id == axis } }
    var frame: [Layer] {
        if workspace == .model, let e = audition { return rig.applying(e,strength:weight).evaluated() }
        return rig.evaluated(time: workspace == .model ? nil : time)
    }
    var folder: URL { FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0] }
    private let queue = DispatchQueue(label:"forge.documents",qos:.utility)
    private var pending: DispatchWorkItem?
    private var revision = UUID()
    func checkpoint() { history.checkpoint(rig); dirty() }
    func dirty() {
        status = "Edited"
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.save() }
        pending = work
        DispatchQueue.main.asyncAfter(deadline:.now()+1.2,execute:work)
    }
    func undo() { rig = history.undo(rig); dirty() }
    func redo() { rig = history.redo(rig); dirty() }
    func newURL(_ title:String) -> URL {
        let name = title.replacingOccurrences(of:"/",with:"-").trimmingCharacters(in:.whitespacesAndNewlines)
        var n = 1
        while true {
            let path = folder.appendingPathComponent((name.isEmpty ? "Untitled" : name) + (n == 1 ? "" : " \(n)")).appendingPathExtension("rigforge")
            if path != url && !FileManager.default.fileExists(atPath:path.path) { return path }
            n += 1
        }
    }
    func save(sharing: Bool = false) {
        pending?.cancel()
        if url == nil { url = newURL("Untitled") }
        guard let path = url else { return }
        let snapshot = rig, token = UUID()
        revision = token
        status = "Saving…"
        queue.async {
            do {
                try ProjectFile.save(snapshot,to:path)
                DispatchQueue.main.async {
                    if self.revision == token && self.status == "Saving…" { self.status = "Saved" }
                    if sharing { self.share = path }
                }
            } catch { DispatchQueue.main.async { self.status = "Save failed"; self.message = error.localizedDescription } }
        }
    }
    func install(_ project: Rig, at path: URL) {
        if status == "Edited" { save() }
        audition = nil; paired = nil; playing = false; time = 0; history = History(); rig = project
        recording = false; selection = rig.layers.last?.id; axis = rig.parameters.first?.id
        url = path; workspace = .model; mode = .select; fit += 1
        if FileManager.default.fileExists(atPath:path.path) { status = "Saved" } else { save() }
    }
    func createGroup() {
        guard let id = selection else { return }
        let points = layer.map { rig.layers[$0].mesh.vertices } ?? rig.controls(id)
        let xs = points.map(\.x), ys = points.map(\.y)
        guard let x = xs.min(), let y = ys.min(), let a = xs.max(), let b = ys.max() else { return }
        checkpoint()
        var d = Deformer(name:"Warp \(rig.deformers.count+1)",pivot:Point(x:(a+x)/2,y:(b+y)/2),width:max(1,a-x),height:max(1,b-y))
        d.parent = layer.flatMap { rig.layers[$0].parent } ?? deformer.flatMap { rig.deformers[$0].parent }
        rig.deformers.append(d)
        _ = rig.reparent(object:id,to:d.id)
        selection = d.id; mode = .mesh
    }
    func keyPose() {
        guard let id = selection, let i = parameter else { return }
        checkpoint()
        let p = rig.parameters[i]
        corner = false
        let pose = rig.pose(object:id,parameter:p.id,value:p.value)
        rig.setPose(object:id,parameter:p.id,value:p.value,offsets:pose.offsets,angle:pose.angle,translation:pose.translation,opacity:pose.opacity)
        recording = true
    }
    func run(_ operation: @escaping () throws -> (() -> Void)) {
        busy = true
        queue.async {
            do {
                let update = try operation()
                DispatchQueue.main.async { self.busy = false; update() }
            } catch {
                DispatchQueue.main.async { self.busy = false; self.message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription }
            }
        }
    }
    func open(_ paths:[URL], replace:Bool = false) {
        let density = step, current = rig
        run {
            var imported = [Layer](), warnings = [String]()
            var w = 0, h = 0
            for path in paths {
                let granted = path.startAccessingSecurityScopedResource()
                defer { if granted { path.stopAccessingSecurityScopedResource() } }
                let ext = path.pathExtension.lowercased()
                if ["rigforge","bak"].contains(ext) {
                    guard paths.count == 1 else { throw CocoaError(.fileReadInvalidFileName) }
                    let project = try ProjectFile.load(path)
                    return {
                        let destination = path.deletingLastPathComponent() == self.folder && ext == "rigforge" ? path : self.newURL(path.deletingPathExtension().lastPathComponent)
                        self.install(project, at:destination)
                    }
                }
                let data = try Data(contentsOf:path, options:.mappedIfSafe)
                func add(_ name:String,_ bytes:Data,_ x:Int,_ y:Int,_ width:Int,_ height:Int,_ alpha:Double,_ visible:Bool) {
                    let mesh = Mesh.generate(rgba:bytes,width:width,height:height,x:x,y:y,step:density)
                    var layer = Layer(name:name,rgba:bytes,width:width,height:height,mesh:mesh)
                    layer.opacity = alpha; layer.visible = visible; imported.append(layer)
                }
                if path.lastPathComponent.hasSuffix(".exp3.json") {
                    guard paths.count == 1 else { throw CocoaError(.fileReadInvalidFileName) }
                    let updated = try Interchange.applying(data,to:current)
                    return { self.checkpoint(); self.rig = updated; self.workspace = .model }
                }
                if ext == "psd" {
                    let psd = try PSD.decode(data)
                    guard max(psd.width,psd.height) <= 16384 && psd.layers.allSatisfy({max($0.width,$0.height) <= 16384}) else { throw CocoaError(.fileReadTooLarge) }
                    warnings += psd.warnings
                    w = psd.width; h = psd.height
                    for l in psd.layers { add(l.name,l.rgba,l.x,l.y,l.width,l.height,l.opacity,l.visible) }
                } else {
                    guard let image = UIImage(data:data)?.cgImage, max(image.width,image.height) <= 16384, image.width*image.height <= 16777216 else { throw CocoaError(.fileReadCorruptFile) }
                    w = image.width; h = image.height
                    var bytes = Data(count:w*h*4)
                    try bytes.withUnsafeMutableBytes { (buf:UnsafeMutableRawBufferPointer) in
                        guard let context = CGContext(data:buf.baseAddress,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { throw CocoaError(.fileReadCorruptFile) }
                        context.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
                        for i in stride(from:0,to:buf.count,by:4) where buf[i+3] > 0 && buf[i+3] < 255 {
                            for j in i...i+2 { buf[j] = UInt8(clamping:Int(buf[j])*255/Int(buf[i+3])) }
                        }
                    }
                    add(path.deletingPathExtension().lastPathComponent,bytes,0,0,w,h,1,true)
                }
            }
            return {
                self.checkpoint()
                if self.rig.layers.isEmpty && self.url == nil { self.rig.width = w; self.rig.height = h; self.fit += 1 }
                for l in imported {
                    let matches = self.rig.layers.indices.filter { self.rig.layers[$0].name == l.name }
                    if replace {
                        guard matches.count == 1, let i = matches.first, self.rig.layers[i].width == l.width, self.rig.layers[i].height == l.height else { warnings.append("Skipped unmatched or resized layer \(l.name)"); continue }
                        self.rig.layers[i].rgba = l.rgba
                    } else { self.rig.layers.append(l); self.selection = l.id }
                }
                if !warnings.isEmpty { self.message = warnings.joined(separator:"\n") }
            }
        }
    }
}
