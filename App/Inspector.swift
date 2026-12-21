import SwiftUI
import RigCore

/// Keep a local draft so decimal entry and slider drags form one undo operation each.
private struct NumericControl: View {
    let title: String
    let value: Double
    let range: ClosedRange<Double>
    var slider = false
    var checkpoint: () -> Void
    var update: (Double) -> Void
    @State private var draft: String?
    @State private var sliding = false
    @FocusState private var focused: Bool

    init(title: String, value: Double, range: ClosedRange<Double>, slider: Bool = false,
         checkpoint: @escaping () -> Void, update: @escaping (Double) -> Void) {
        self.title = title
        self.value = value
        self.range = range
        self.slider = slider
        self.checkpoint = checkpoint
        self.update = update
    }

    private var text: String {
        value.formatted(.number.grouping(.never).precision(.fractionLength(0...3)))
    }

    private func commit() {
        defer { draft = nil }
        guard let draft, let number = try? Double(draft, format: .number),
              number.isFinite else { return }
        let result = min(range.upperBound, max(range.lowerBound, number))
        guard value != result else { return }
        checkpoint()
        update(result)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(title).lineLimit(1)
                Spacer(minLength: 3)
                TextField(title, text: Binding(get: { draft ?? text }, set: { draft = $0 }))
                    .multilineTextAlignment(.trailing).monospacedDigit()
                    .autocorrectionDisabled().keyboardType(.numbersAndPunctuation)
                    .submitLabel(.done).focused($focused)
                    .onSubmit { focused = false }
                    .onChange(of: focused) { _, active in if !active { commit() } }
                    .frame(width: 84, height: 36).padding(.horizontal, 6)
                    .background(Color.raised, in: RoundedRectangle(cornerRadius: 4))
                    .accessibilityLabel(title)
            }.frame(minHeight: 44)
            if slider {
                Slider(value: Binding(get: { min(range.upperBound, max(value, range.lowerBound)) }, set: {
                    if !sliding { checkpoint(); sliding = true }
                    update($0)
                }), in: range, onEditingChanged: { editing in
                    if !editing { sliding = false }
                }).accessibilityLabel(title)
            }
        }
    }
}

struct Inspector: View {
    @ObservedObject var s: Studio
    @State private var confirmingRemesh = false
    @State private var nameDraft: String?
    @FocusState private var editingName: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 5) {
                if let i = s.layer {
                    layerControls(s.rig.layers[i], index: i)
                } else if let i = s.deformer {
                    deformerControls(s.rig.deformers[i])
                } else {
                    header("Inspector")
                    Text("Select artwork or a warp to edit its properties.")
                        .foregroundStyle(.secondary).padding(.vertical, 8)
                }
                Divider()
                if s.workspace == .model && !s.rig.parameters.isEmpty {
                    Expressions(s:s)
                }
                header("Tools")
                NumericControl(title: "Brush radius", value: s.radius, range: 1...512,
                               slider: true, checkpoint: {}) { s.radius = $0 }
                NumericControl(title:"Strength", value:s.strength,range:0.01...1,slider:true,checkpoint:{}) { s.strength = $0 }
                NumericControl(title:"Falloff", value:s.falloff,range:0.25...5,slider:true,checkpoint:{}) { s.falloff = $0 }
                if s.layer == nil { stepControl }
            }
            .font(.subheadline).padding(.horizontal, 14).padding(.vertical, 10)
            .id(s.selection)
        }
        .background(Color.panel)
        .onChange(of: s.selection) { _, _ in nameDraft = nil }
        .confirmationDialog("Generate a new mesh?", isPresented: $confirmingRemesh) {
            Button("Replace mesh", role: .destructive) { remesh() }
        } message: {
            Text("This resets vertex edits and rebuilds the mesh around the artwork at its current average offset.")
        }
    }

    private func header(_ title: String) -> some View {
        Text(title.uppercased()).font(.caption.weight(.semibold))
            .tracking(1).foregroundStyle(.secondary).padding(.top, 10)
    }

    private var stepControl: some View {
        Stepper(value: $s.step, in: 4...256, step: 4) {
            VStack(alignment: .leading) {
                Text("Mesh step")
                Text("\(s.step) px").monospacedDigit().foregroundStyle(.secondary)
            }
        }.frame(minHeight: 44)
    }

    private func identity(_ name: String, id: UUID) -> some View {
        TextField("Name", text: Binding(get: { nameDraft ?? name }, set: { nameDraft = $0 }))
            .font(.headline).textFieldStyle(.roundedBorder).frame(minHeight: 44)
            .submitLabel(.done).focused($editingName).onSubmit { editingName = false }
            .onChange(of: editingName) { _, active in
                guard !active, s.selection == id, let draft = nameDraft else { return }
                nameDraft = nil
                let result = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !result.isEmpty, result != name else { return }
                s.checkpoint()
                if let i = s.layer { s.rig.layers[i].name = result }
                if let i = s.deformer { s.rig.deformers[i].name = result }
            }
    }

    private func layerBinding<T>(_ layer: Layer, _ key: WritableKeyPath<Layer,T>) -> Binding<T> {
        Binding(get: { layer[keyPath:key] }, set: { newValue in
            guard s.selection == layer.id, let i = s.layer else { return }
            s.checkpoint()
            s.rig.layers[i][keyPath:key] = newValue
        })
    }

    private func layerControls(_ layer: Layer, index: Int) -> some View {
        Group {
            header("Artwork")
            identity(layer.name, id: layer.id)
            Text("\(layer.width) × \(layer.height) px  ·  \(layer.mesh.vertices.count) vertices")
                .font(.caption).foregroundStyle(.secondary)
            Toggle("Visible", isOn: layerBinding(layer, \.visible)).frame(minHeight: 44)
            Toggle("Lock edits", isOn: layerBinding(layer, \.locked)).frame(minHeight: 44)
            VStack(alignment: .leading, spacing: 5) {
                opacityControl(layer).disabled(s.corner)
                HStack {
                    Text("Order \(index + 1)").monospacedDigit()
                    Spacer()
                    Tool("Send backward", "chevron.down") { shift(layer.id, -1) }.disabled(index == 0)
                    Tool("Bring forward", "chevron.up") { shift(layer.id, 1) }.disabled(index + 1 >= s.rig.layers.count)
                }
                Divider()
                header("Clipping")
                Picker("Mask", selection: layerBinding(layer, \.mask)) {
                    Text("None").tag(nil as UUID?)
                    ForEach(s.rig.layers.filter { $0.id != layer.id }) { other in
                        Text(other.name).tag(Optional(other.id))
                    }
                }.pickerStyle(.menu).frame(minHeight: 44)
                if layer.mask != nil {
                    Toggle("Invert mask", isOn: layerBinding(layer, \.invertedMask))
                        .frame(minHeight: 44)
                }
                hierarchy(layer.id, parent: layer.parent)
                if recordingPose(layer.id) != nil { poseControls(layer.id) }
                Divider()
                header("Topology")
                stepControl
                if s.rig.poses.contains(where: { $0.object == layer.id }) {
                    Text("Keyforms depend on this vertex layout. Edit the pose with Vertex or Brush.")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Button("Generate mesh · \(s.step) px") { confirmingRemesh = true }
                        .frame(minHeight: 44)
                    Button("Subdivide triangles") {
                        var mesh = layer.mesh
                        guard mesh.subdivide() else {
                            s.message = "Cannot subdivide an empty mesh or exceed the triangle budget."
                            return
                        }
                        if let i = s.layer, s.selection == layer.id {
                            s.checkpoint()
                            s.rig.layers[i].mesh = mesh
                            s.mode = .mesh
                        }
                    }.disabled(layer.mesh.indices.isEmpty || layer.mesh.indices.count > 375000)
                        .frame(minHeight: 44)
                }
            }.disabled(layer.locked || s.workspace != .model)
        }
    }

    private func shift(_ id: UUID, _ amount: Int) {
        guard let i = s.layer, id == s.selection, s.rig.layers.indices.contains(i + amount) else { return }
        s.checkpoint()
        s.rig.layers.swapAt(i, i + amount)
    }

    private func remesh() {
        guard let i = s.layer else { return }
        let l = s.rig.layers[i], step = s.step
        guard !l.locked, !s.rig.poses.contains(where: { $0.object == l.id }) else { return }
        s.run {
            var x = 0.0, y = 0.0
            for (p,t) in zip(l.mesh.vertices,l.mesh.uv) {
                x += p.x - t.x * Double(l.width)
                y += p.y - t.y * Double(l.height)
            }
            let n = Double(max(1,l.mesh.vertices.count))
            var mesh = Mesh.generate(rgba: l.rgba, width: l.width, height: l.height,
                                     x: 0, y: 0, step: step)
            for j in mesh.vertices.indices {
                mesh.vertices[j].x += x/n
                mesh.vertices[j].y += y/n
            }
            return {
                guard let index = s.layer, s.selection == l.id,
                      s.rig.layers[index].mesh == l.mesh,
                      !s.rig.poses.contains(where: { $0.object == l.id }) else { return }
                s.checkpoint()
                s.rig.layers[index].mesh = mesh
                s.mode = .mesh
            }
        }
    }

    private func hierarchy(_ id: UUID, parent: UUID?) -> some View {
        Group {
            Divider()
            header("Hierarchy")
            Picker("Parent", selection: Binding<UUID?>(get: { parent }, set: { target in
                guard target != parent, s.selection == id else { return }
                var copy = s.rig
                guard copy.reparent(object: id, to: target) else {
                    s.message = "A warp cannot be parented to one of its children."
                    return
                }
                do { try copy.validate() }
                catch { s.message = error.localizedDescription; return }
                s.checkpoint()
                s.rig = copy
            })) {
                Text("Root").tag(nil as UUID?)
                ForEach(s.rig.deformers.filter { $0.id != id }) { d in
                    Text(d.name).tag(Optional(d.id))
                }
            }.pickerStyle(.menu).frame(minHeight: 44)
            Button(action: s.createGroup) {
                Label("Wrap in deformer", systemImage: "square.dashed.inset.filled")
            }.frame(minHeight: 44)
        }
    }

    private func recordingPose(_ object: UUID) -> Pose? {
        guard s.recording, s.workspace == .model, let i = s.parameter else { return nil }
        let p = s.rig.parameters[i]
        return s.editingPose(object,p)
    }

    private func record(_ id: UUID, _ key: WritableKeyPath<Pose,Double>, _ value: Double) {
        guard var pose = recordingPose(id) else { return }
        pose[keyPath:key] = value
        s.write(pose)
        s.dirty()
    }

    private func opacityControl(_ l: Layer) -> some View {
        let pose = recordingPose(l.id)
        let opacity = min(1,max(0,l.opacity + (pose?.opacity ?? 0)))
        return NumericControl(title: pose == nil ? "Opacity %" : "Key opacity %", value: opacity * 100,
                              range: 0...100, slider: true, checkpoint: s.checkpoint) { v in
            guard s.selection == l.id, let i = s.layer else { return }
            if pose != nil { record(l.id, \.opacity, v/100 - l.opacity) }
            else { s.rig.layers[i].opacity = v/100; s.dirty() }
        }
    }

    @ViewBuilder private func poseControls(_ id: UUID) -> some View {
        if let pose = recordingPose(id) {
            header("Keyform offsets")
            NumericControl(title: "Angle °", value: pose.angle, range: -180...180,
                           slider: true, checkpoint: s.checkpoint) { record(id, \.angle, $0) }
            NumericControl(title: "Move X", value: pose.translation.x, range: -65536...65536,
                           checkpoint: s.checkpoint) { record(id, \.translation.x, $0) }
            NumericControl(title: "Move Y", value: pose.translation.y, range: -65536...65536,
                           checkpoint: s.checkpoint) { record(id, \.translation.y, $0) }
        }
    }

    private func baseField(_ d: Deformer, _ title: String, _ key: WritableKeyPath<Deformer,Double>,
                           range: ClosedRange<Double> = -65536...65536, slider: Bool = false) -> some View {
        NumericControl(title: title, value: d[keyPath:key], range: range, slider: slider,
                       checkpoint: s.checkpoint) { v in
            guard s.selection == d.id, let i = s.deformer else { return }
            s.rig.deformers[i][keyPath:key] = v
            s.dirty()
        }
    }

    private func deformerControls(_ d: Deformer) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            header("Warp & rotation")
            identity(d.name, id: d.id)
            if recordingPose(d.id) != nil {
                poseControls(d.id)
                Text("Leave keyform recording to edit the pivot, scale and grid.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                baseField(d,"Angle °",\.angle,range: -180...180,slider: true)
                baseField(d,"Scale",\.scale,range: 0.01...10)
                baseField(d,"Move X",\.translation.x)
                baseField(d,"Move Y",\.translation.y)
                Divider()
                header("Region")
                baseField(d,"Pivot X",\.pivot.x)
                baseField(d,"Pivot Y",\.pivot.y)
                baseField(d,"Width",\.width,range: 1...65536)
                baseField(d,"Height",\.height,range: 1...65536)
                grid(d)
            }
            hierarchy(d.id, parent: d.parent)
        }.disabled(s.workspace != .model)
    }

    private func grid(_ d: Deformer) -> some View {
        let editable = d.offsets.allSatisfy { $0.x == 0 && $0.y == 0 } && !s.rig.poses.contains { $0.object == d.id }
        return Stepper("Grid \(d.divisions) × \(d.divisions)", value: Binding(get: { d.divisions }, set: { n in
            guard editable, let i = s.deformer, d.id == s.selection else { return }
            s.checkpoint()
            s.rig.deformers[i].divisions = n
            s.rig.deformers[i].offsets = Array(repeating: Point(x:0,y:0), count:(n+1)*(n+1))
        }), in: 1...64).disabled(!editable).frame(minHeight: 44)
    }
}
