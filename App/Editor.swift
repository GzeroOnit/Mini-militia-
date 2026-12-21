import SwiftUI
import UniformTypeIdentifiers
import RigCore

struct ShareSheet: UIViewControllerRepresentable {
    let file: URL
    func makeUIViewController(context:Context)->UIActivityViewController {
        UIActivityViewController(activityItems:[file],applicationActivities:nil)
    }
    func updateUIViewController(_ controller:UIActivityViewController,context:Context) {}
}
struct Editor: View {
    @StateObject private var s = Studio()
    @Environment(\.scenePhase) private var phase
    @AppStorage("left") private var left = false
    @AppStorage("pencil") private var pencil = false
    @AppStorage("layers") private var layers = true
    @AppStorage("details") private var details = true
    @AppStorage("dock") private var dock = true
    @State private var importing = false
    @State private var replacing = false
    @State private var library = false
    @State private var commands = false
    @State private var focus = false
    @State private var search = ""
    @State private var query = ""

    var body: some View {
        GeometryReader { geo in
            VStack(spacing:1) {
                bar
                HStack(spacing:1) {
                    if !focus && s.workspace == .model { side(left,geo.size.width) }
                    if !focus && s.workspace == .animate && details && left { TrackInspector(s:s) }
                    center(geo.size.width)
                    if !focus && s.workspace == .animate && details && !left { TrackInspector(s:s) }
                    if !focus && s.workspace == .model { side(!left,geo.size.width) }
                }
                if dock && !focus {
                    if s.workspace == .model { Parameters(s:s).frame(height:144).background(Color.panel) }
                    else { Timeline(s:s).frame(height:221).background(Color.panel) }
                }
            }
        }
        .font(.system(size:14,weight:.medium)).background(Color.graphite)
        .disabled(s.busy)
        .task(id: s.playing) {
            let end = s.rig.duration, fps = s.rig.fps
            guard s.playing else { return }
            let start = ProcessInfo.processInfo.systemUptime - (s.time >= end ? 0 : s.time)
            while s.playing && !Task.isCancelled {
                let elapsed = ProcessInfo.processInfo.systemUptime - start
                if !s.loop && elapsed >= end {
                    s.time = end
                    s.playing = false
                    return
                }
                let position = elapsed.truncatingRemainder(dividingBy: end)
                s.time = floor(position * fps) / fps
                try? await Task.sleep(nanoseconds: UInt64(1_000_000_000 / min(60, max(1, fps))))
            }
        }
        .overlay { if s.busy { ProgressView().padding().background(.thickMaterial,in:RoundedRectangle(cornerRadius:10)) } }
        .onChange(of:phase) { _,p in if p != .active { s.playing = false; if s.status == "Edited" { s.save() } } }
        .onChange(of:s.workspace) { _,_ in s.playing = false; s.recording = false }
        .sheet(isPresented:$library) { Library(s:s) }
        .sheet(isPresented:$commands) { palette }
        .sheet(isPresented:Binding(get:{s.share != nil},set:{if !$0 { s.share = nil }})) {
            if let file = s.share { ShareSheet(file:file) }
        }
        .alert("RigForge",isPresented:Binding(get:{s.message != nil},set:{if !$0 { s.message = nil }})) {
            Button("OK") { s.message = nil }
        } message: { Text(s.message ?? "") }
        .fileImporter(isPresented:$importing,allowedContentTypes:[.data],allowsMultipleSelection:true) { result in
            do { s.open(try result.get(),replace:replacing) } catch { s.message = error.localizedDescription }
        }
    }
    func pick(_ replace:Bool = false) { replacing = replace; importing = true }
    func render(_ animation:Bool) {
        var snapshot = s.rig
        if !animation && (s.workspace != .model || s.audition != nil) {
            snapshot.layers = s.frame
            snapshot.deformers = []; snapshot.poses = []
        }
        s.run {
            let file = try RigSurface.export(rig:snapshot,animated:animation)
            return { s.share = file }
        }
    }
    func exchange(_ motion:Bool) {
        let rig = s.rig
        s.run {
            let data = try motion ? Interchange.motion(rig) : Interchange.expression(rig)
            let file = FileManager.default.temporaryDirectory.appendingPathComponent(motion ? "RigForge.motion3.json" : "RigForge.exp3.json")
            try data.write(to:file,options:.atomic)
            return { s.share = file }
        }
    }
    var bar: some View {
        HStack(spacing:0) {
            Tool("Projects","square.grid.2x2") { library = true }
            Tool("Import","square.and.arrow.down") { pick() }.keyboardShortcut("i")
            Tool("Save","externaldrive") { s.save() }.keyboardShortcut("s")
            Divider().frame(height:24)
            Tool("Undo","arrow.uturn.backward") { s.undo() }.disabled(!s.history.canUndo).keyboardShortcut("z")
            Tool("Redo","arrow.uturn.forward") { s.redo() }.disabled(!s.history.canRedo).keyboardShortcut("z",modifiers:[.command,.shift])
            Spacer(minLength:0)
            ForEach(Workspace.allCases,id:\.self) { space in
                Button { s.workspace = space; focus = false } label: {
                    Text(space.rawValue).lineLimit(1).padding(.horizontal,12).frame(height:48)
                        .foregroundStyle(s.workspace == space ? Color.mintInk : Color(white:0.78))
                        .overlay(alignment:.bottom) { if s.workspace == space { Rectangle().fill(Color.mintInk).frame(height:2) } }
                }.buttonStyle(.plain)
            }
            Spacer(minLength:0)
            Tool("Commands","magnifyingglass") { commands = true }.keyboardShortcut("k")
            Menu {
                Button("Share editable project") { s.save(sharing:true) }
                Button("Transparent PNG") { render(false) }
                Button("Animated GIF") { render(true) }
                Button("Parameter motion · motion3.json") { exchange(true) }
                Button("Model values · exp3.json") { exchange(false) }
            } label: { Image(systemName:"square.and.arrow.up").frame(width:44,height:44) }
            Menu {
                Toggle("Left-handed layout",isOn:$left)
                Toggle("Pencil-only drags",isOn:$pencil)
                if s.workspace == .model { Toggle("Layers",isOn:$layers) }
                if s.workspace != .preview { Toggle("Inspector",isOn:$details) }
                Toggle("Bottom dock",isOn:$dock)
                Button("Update artwork by name") { pick(true) }
            } label: { Image(systemName:"slider.horizontal.3").frame(width:44,height:44) }
            if focus && s.workspace != .model {
                Tool(s.playing ? "Pause" : "Play",s.playing ? "pause.fill" : "play.fill") { s.playing.toggle() }
            }
            Tool("Focus","viewfinder",focus) { focus.toggle() }.keyboardShortcut("f")
        }.background(Color.panel)
    }
    func center(_ width:CGFloat) -> some View {
        VStack(spacing:0) {
            if !focus && s.workspace == .model {
                HStack(spacing:0) {
                    Tool("Layers",left ? "sidebar.right" : "sidebar.left",layers && (width >= 850 || !details)) {
                        if width < 850 && details { details = false; layers = true }
                        else { layers.toggle() }
                    }
                    Spacer()
                    if s.workspace == .model {
                        ForEach(Mode.allCases,id:\.self) { mode in
                            Tool(mode.rawValue,icon(mode),s.mode == mode) { s.mode = mode }
                        }
                    }
                    Spacer()
                    Tool("Inspector",left ? "sidebar.left" : "sidebar.right",details) { details.toggle() }
                }.background(Color.panel)
            }
            Stage(s:s,pencil:pencil)
                .overlay {
                    if s.rig.layers.isEmpty {
                        VStack(spacing:14) {
                            Image(systemName:"point.3.connected.trianglepath.dotted").font(.system(size:38)).foregroundStyle(Color.mintInk)
                            Text("RigForge").font(.title2.bold())
                            Button("Import PSD or PNG") { pick() }.buttonStyle(.borderedProminent)
                            Button("Open projects") { library = true }
                        }.padding(22).background(Color.graphite.opacity(0.96))
                    }
                }
            if !focus {
                HStack {
                    Button("\(Int(s.zoom*100))% · Fit") { s.fit += 1; s.zoom = 1 }
                    if s.workspace == .animate {
                        Tool("Motion inspector","list.bullet.rectangle",details) { details.toggle() }
                    }
                    Spacer()
                    Text(s.url?.deletingPathExtension().lastPathComponent ?? "Untitled").lineLimit(1)
                    Text(s.status).foregroundStyle(.secondary)
                    Tool("Bottom dock","rectangle.bottomthird.inset.filled",dock) { dock.toggle() }
                }.padding(.leading,12).font(.caption).background(Color.panel)
            }
        }
    }
    func icon(_ m:Mode)->String {
        switch m { case .select:return "arrow.up.and.down.and.arrow.left.and.right"
        case .mesh:return "point.3.connected.trianglepath.dotted"
        case .brush:return "paintbrush"
        case .add:return "plus.circle" }
    }
    @ViewBuilder func side(_ inspector:Bool,_ width:CGFloat)->some View {
        if inspector {
            if details { Inspector(s:s).frame(width:244).background(Color.panel) }
        } else if layers && (width >= 850 || !details) {
            VStack(alignment:.leading,spacing:4) {
                Text("PARTS").font(.caption.bold()).foregroundStyle(.secondary)
                TextField("Filter layers",text:$search).textFieldStyle(.roundedBorder)
                ScrollView {
                    LazyVStack(spacing:1) {
                        ForEach(s.rig.deformers) { d in
                            row(d.name,d.id,"square.dashed")
                        }
                        Divider()
                        ForEach(s.rig.layers.reversed()) { l in
                            row(l.name,l.id,l.locked ? "lock" : (l.visible ? "square.stack.3d.up" : "eye.slash"))
                        }
                    }
                }
                Button { s.createGroup() } label: { Label("Add deformer",systemImage:"plus").frame(height:44) }.disabled(s.selection == nil)
            }.padding(10).frame(width:196).background(Color.panel)
        }
    }
    @ViewBuilder func row(_ name:String,_ id:UUID,_ symbol:String)->some View {
        if search.isEmpty || name.localizedCaseInsensitiveContains(search) {
            Button { s.selection = id } label: {
                Label(name,systemImage:symbol).lineLimit(1).padding(.horizontal,8)
                    .frame(maxWidth:.infinity,minHeight:42,alignment:.leading)
                    .background(s.selection == id ? Color.mintInk.opacity(0.14) : .clear)
                    .foregroundStyle(s.selection == id ? Color.mintInk : .primary)
            }
        }
    }
    var palette: some View {
        NavigationStack {
            List {
                command("Import artwork · PSD, PNG, ArtMesh","Alpha-aware mesh generation runs on import.") { pick() }
                command("Warp / rotation deformer","Wrap the selected object in a control grid. Use Inspector for pivot and angle.") { s.createGroup(); details = true }
                command("Mesh editing · vertex","Drag near a vertex. Pinch and rotate to navigate.") { s.workspace = .model; s.mode = .mesh }
                command("Keyform · bind","Select an object and parameter, set the value, then tap Keyform and drag.") { s.workspace = .model; dock = true }
                command("Motion curves · timeline","Animate a bound parameter by adding keys at different times.") { s.workspace = .animate; dock = true }
                command("Reimport · update PSD","Replace matching pixel data by unique name and dimensions.") { pick(true) }
            }.searchable(text:$query).navigationTitle("Commands")
        }
    }
    @ViewBuilder func command(_ title:String,_ help:String,_ action:@escaping ()->Void)->some View {
        if query.isEmpty || (title+help).localizedCaseInsensitiveContains(query) {
            Button { commands = false; DispatchQueue.main.asyncAfter(deadline:.now()+0.35,execute:action) } label: {
                VStack(alignment:.leading) { Text(title); Text(help).foregroundStyle(.secondary).font(.caption) }
            }
        }
    }
}
