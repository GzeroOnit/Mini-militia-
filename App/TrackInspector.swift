import SwiftUI
import RigCore

/// A precise jump list complements the horizontally zoomable timeline.
struct TrackInspector: View {
    @ObservedObject var s: Studio

    var body: some View {
        VStack(alignment:.leading,spacing:8) {
            Text("MOTION").font(.caption.bold()).foregroundStyle(.secondary)
            if let i = s.parameter {
                let p = s.rig.parameters[i]
                Text(p.name).font(.headline).lineLimit(2)
                Text("\(p.keys.count) keys · \(s.rig.fps.formatted()) fps").font(.caption).foregroundStyle(.secondary)
                Divider()
                ScrollView {
                    LazyVStack(spacing:1) {
                        ForEach(p.keys) { k in
                            let selected = abs(k.time - s.time) < 0.000001
                            Button {
                                s.playing = false
                                s.time = k.time
                            } label: {
                                HStack {
                                    Image(systemName:"diamond.fill").font(.caption)
                                    VStack(alignment:.leading) {
                                        Text("Frame \(Int((k.time*s.rig.fps).rounded()))")
                                        Text(k.curve.rawValue).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text(k.value,format:.number.precision(.fractionLength(2))).monospacedDigit()
                                }.padding(.horizontal,8).frame(minHeight:52)
                                    .foregroundStyle(selected ? Color.mintInk : .primary)
                                    .background(selected ? Color.mintInk.opacity(0.13) : .clear)
                            }.buttonStyle(.plain)
                        }
                    }
                    if p.keys.isEmpty { Text("Move the timeline slider to set this parameter at the current frame.").foregroundStyle(.secondary) }
                }
                Divider()
                Text("TRACK").font(.caption.bold()).foregroundStyle(.secondary)
                Picker("Track",selection:$s.axis) {
                    ForEach(s.rig.parameters) { item in Text(item.name).tag(Optional(item.id)) }
                }.frame(height:44)
            } else {
                Text("Select a parameter in the timeline. Create parameters in Model.").foregroundStyle(.secondary)
                Spacer()
            }
        }.padding(14).frame(width:220).background(Color.panel)
    }
}
