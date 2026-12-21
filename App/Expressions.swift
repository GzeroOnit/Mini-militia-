import SwiftUI
import RigCore

struct Expressions:View {
    @ObservedObject var s:Studio
    @State private var name = ""
    @State private var amount = 1.0
    @State private var selected:ExpressionPreset?
    var body:some View {
        VStack(alignment:.leading,spacing:10) {
            Text("EXPRESSIONS").font(.caption.bold()).foregroundStyle(.secondary)
            HStack {
                TextField("New expression",text:$name).textFieldStyle(.roundedBorder)
                Tool("Capture changed values","plus") {
                    s.checkpoint()
                    s.rig.captureExpression(name)
                    name = ""
                }.disabled(name.isEmpty || s.rig.parameters.isEmpty || (s.rig.expressions ?? []).contains(where:{$0.name == name}))
            }
            ForEach(s.rig.expressions ?? []) { e in
                HStack {
                    Button(e.name) {
                        s.recording = false
                        selected = e; amount = 1
                    }.lineLimit(1)
                    Spacer()
                    Tool("Delete expression","trash") {
                        selected = nil; s.audition = nil; s.checkpoint(); s.rig.expressions?.removeAll { $0.id == e.id }
                    }
                }
            }
            if let e = selected {
                Text(e.name).font(.caption)
                Slider(value:$amount,in:0...1)
                HStack {
                    Button("Cancel") { selected = nil; s.audition = nil }
                    Spacer()
                    Button("Apply") {
                        s.checkpoint()
                        s.rig = s.rig.applying(e,strength:amount)
                        selected = nil; s.audition = nil
                    }
                }
            }
        }
        .onChange(of:amount) { _,_ in update() }
        .onChange(of:selected?.id) { _,_ in update() }
        .onDisappear { s.audition = nil }
    }
    func update() {
        if let e = selected {
            s.audition = e; s.weight = amount
        }
    }
}
