import SwiftUI
import RigCore

struct Parameters: View {
    @ObservedObject var s: Studio
    @State private var configuring = false
    @State private var query = ""
    func add(_ name:String) {
        let p = Parameter(name:name)
        s.checkpoint(); s.rig.parameters.append(p); s.axis = p.id; s.recording = false
    }
    var body: some View {
        HStack(spacing:12) {
            VStack(alignment:.leading,spacing:0) {
                Menu {
                    Button("Custom parameter") { add("Parameter \(s.rig.parameters.count+1)"); configuring = true }
                    ForEach(["AngleX","AngleY","AngleZ","EyeLOpen","EyeROpen","EyeLSmile","EyeRSmile","EyeBallX","EyeBallY","BrowLY","BrowRY","MouthOpenY","MouthForm","BodyAngleX","BodyAngleY","BodyAngleZ","Breath"],id:\.self) { name in
                        Button(name) { add("Param"+name) }
                    }
                } label: { Label("Parameter",systemImage:"plus").frame(height:44) }
                Button("Edit range") { s.recording = false; configuring = true }.frame(height:44).disabled(s.parameter == nil)
                Button("Reset all") {
                    s.recording = false
                    for i in s.rig.parameters.indices {
                        let value = s.rig.parameters[i].defaultValue
                        s.rig.parameters[i].value = value
                    }
                    s.dirty()
                }.frame(height:44)
            }
            Divider()
            if let i = s.parameter, let y = s.otherAxis {
                VStack(spacing:0) {
                    AxisPad(s:s,x:s.rig.parameters[i],y:y)
                    Button(s.corner ? "End corner" : "Edit corner") {
                        if s.corner { s.recording = false }
                        else { s.corner = true; s.recording = true }
                    }.frame(height:44).disabled(!s.corner && !atCorner(s.rig.parameters[i],y))
                }
            }
            if s.rig.parameters.isEmpty {
                Text("Add a parameter, select a layer and set a keyform to start rigging.").foregroundStyle(.secondary).frame(maxWidth:.infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing:0) {
                        ForEach(s.rig.parameters) { p in track(p) }
                    }
                }
            }
            VStack(spacing:0) {
                Button(s.recording ? "End posing" : "+ Keyform") {
                    if s.recording { s.recording = false } else { s.keyPose() }
                }.buttonStyle(.borderedProminent).frame(height:44)
                Button("Three keys") {
                    guard let i = s.parameter else { return }
                    let p = s.rig.parameters[i]
                    for v in [p.min,p.max,p.defaultValue] { s.rig.parameters[i].value = v; s.keyPose() }
                    s.recording = false
                }.frame(height:44)
                Button("Delete key") {
                    guard let i = s.parameter else { return }
                    let p = s.rig.parameters[i]
                    s.checkpoint()
                    s.rig.poses.removeAll { $0.object == s.selection && $0.parameter == p.id && $0.value == p.value && $0.secondParameter == nil }
                    s.recording = false
                }.frame(height:44)
            }.disabled(s.parameter == nil || (s.layer == nil && s.deformer == nil))
        }.padding(.horizontal)
        .sheet(isPresented:$configuring) {
            if let i = s.parameter { ParameterSettings(s:s,p:s.rig.parameters[i]) }
        }
    }
    func atCorner(_ x:Parameter,_ y:Parameter)->Bool {
        guard s.layer != nil || s.deformer != nil else { return false }
        func extreme(_ parameter:RigCore.Parameter) -> Bool {
            let v:Double = parameter.value
            if v == parameter.defaultValue { return false }
            return v == parameter.min || v == parameter.max
        }
        return extreme(x) && extreme(y)
    }
    func track(_ p:Parameter)->some View {
        let poses = s.rig.poses.filter { $0.object == s.selection && $0.parameter == p.id && $0.secondParameter == nil }
        let value = Binding<Double>(get:{p.value},set:{ v in
            guard let i = s.rig.parameters.firstIndex(where:{$0.id == p.id}) else { return }
            s.axis = p.id; s.recording = false; s.rig.parameters[i].value = min(p.max,max(p.min,v)); s.dirty()
        })
        return HStack {
            Button(p.name) { s.axis = p.id; s.recording = false }.lineLimit(1).frame(width:134,height:48,alignment:.leading)
                .foregroundStyle(s.axis == p.id ? Color.mintInk : .primary)
            Slider(value:value,in:p.min...p.max)
                .overlay(alignment:.bottomLeading) {
                    GeometryReader { geo in
                        ForEach(poses) { key in
                            let fraction = CGFloat((key.value - p.min) / (p.max - p.min))
                            Circle().fill(Color.mintInk).frame(width:6,height:6)
                                .position(x:14 + (geo.size.width - 28) * fraction,y:geo.size.height)
                        }
                    }.allowsHitTesting(false)
                }
            TextField("Value",value:value,format:.number.precision(.fractionLength(2))).frame(width:68).monospacedDigit().textFieldStyle(.roundedBorder)
        }.background(s.axis == p.id ? Color.raised : .clear)
    }
}
struct ParameterSettings: View {
    @ObservedObject var s:Studio
    @State var p:Parameter
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                TextField("Name",text:$p.name)
                LabeledContent("Minimum") { TextField("Min",value:$p.min,format:.number) }
                LabeledContent("Neutral") { TextField("Default",value:$p.defaultValue,format:.number) }
                LabeledContent("Maximum") { TextField("Max",value:$p.max,format:.number) }
                Section("Pair horizontal axis with") {
                    Picker("Vertical axis",selection:$s.paired) {
                        Text("None").tag(nil as UUID?)
                        ForEach(s.rig.parameters.filter { $0.id != p.id }) { q in Text(q.name).tag(Optional(q.id)) }
                    }
                }
                Section("Secondary motion · drive this parameter from") {
                    ForEach(s.rig.parameters.filter { $0.id != p.id }) { input in
                        Button(input.name) {
                            s.checkpoint()
                            s.rig.physics.removeAll { $0.output == p.id }
                            s.rig.physics.append(RigCore.Spring(input:input.id,output:p.id))
                        }
                    }
                    ForEach(s.rig.physics.filter { $0.output == p.id }) { spring in
                        SpringEditor(s:s,spring:spring)
                        Button("Disconnect " + (s.rig.parameters.first {$0.id == spring.input}?.name ?? "spring")) {
                            s.checkpoint(); s.rig.physics.removeAll { $0.id == spring.id }
                        }
                    }
                }
            }.navigationTitle("Parameter").toolbar {
                Button("Done") {
                    if let i = s.rig.parameters.firstIndex(where:{$0.id == p.id}) {
                        p.value = min(p.max,max(p.min,p.value))
                        s.checkpoint(); s.rig.parameters[i] = p
                    }
                    dismiss()
                }.disabled(p.min >= p.max || p.min < -1e6 || p.max > 1e6 || p.defaultValue < p.min || p.defaultValue > p.max || p.name.isEmpty)
            }
        }
    }
}

struct AxisPad: View {
    @ObservedObject var s: Studio
    let x: Parameter
    let y: Parameter
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let px = w * CGFloat((x.value-x.min)/(x.max-x.min))
            let py = h * CGFloat((y.max-y.value)/(y.max-y.min))
            ZStack(alignment:.topLeading) {
                Rectangle().fill(Color.graphite)
                Rectangle().fill(Color.raised).frame(width:1).offset(x:w/2)
                Rectangle().fill(Color.raised).frame(height:1).offset(y:h/2)
                Circle().fill(Color.mintInk).frame(width:12,height:12)
                    .position(x:px,y:py)
            }.contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).onChanged { g in
                guard let i = s.rig.parameters.firstIndex(where:{$0.id == x.id}),
                      let j = s.rig.parameters.firstIndex(where:{$0.id == y.id}) else { return }
                s.recording = false
                let u = min(1,max(0,g.location.x/w)), v = min(1,max(0,g.location.y/h))
                s.rig.parameters[i].value = u == 1 ? x.max : x.min+u*(x.max-x.min)
                s.rig.parameters[j].value = v == 1 ? y.min : y.max-v*(y.max-y.min)
                s.dirty()
            })
        }.frame(width:106,height:96).accessibilityLabel(x.name+" and "+y.name)
    }
}

private struct SpringEditor:View {
    @ObservedObject var s:Studio
    let spring:RigCore.Spring
    @State private var moving = false

    private func adjust(_ label:String,_ field:WritableKeyPath<RigCore.Spring,Double>,_ range:ClosedRange<Double>) -> some View {
        let binding = Binding<Double>(get:{ spring[keyPath:field] },set:{ x in
            guard let i = s.rig.physics.firstIndex(where:{$0.id == spring.id}) else { return }
            if !moving { s.checkpoint(); moving = true }
            s.rig.physics[i][keyPath:field] = x
            s.dirty()
        })
        return VStack {
            LabeledContent(label) { Text(spring[keyPath:field],format:.number.precision(.fractionLength(2))) }
            Slider(value:binding,in:range,onEditingChanged:{ if !$0 { moving = false } })
        }
    }
    var body:some View {
        Group {
            adjust("Frequency · Hz",\.frequency,0.1...10)
            adjust("Damping",\.damping,0.01...2)
            adjust("Gain · negative reverses motion",\.gain,-5...5)
        }
    }
}
