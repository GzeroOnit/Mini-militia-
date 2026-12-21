import SwiftUI
import RigCore

struct Timeline: View {
    @ObservedObject var s: Studio
    @State private var loop = true
    @State private var zoom = 1.0
    @State private var copied: Key?
    @State private var editing = false
    @State private var showNumbers = false
    @State private var frameText = ""
    @State private var valueText = ""
    private var end: Double { s.rig.duration }
    private var fps: Double { s.rig.fps }
    private var track: Parameter? { s.parameter.map { s.rig.parameters[$0] } }
    private var key: Key? { track?.keys.first { abs($0.time - s.time) < 1e-8 } }
    private var editable: Bool { s.workspace == .animate }

    var body: some View {
        VStack(spacing: 0) {
            transport
            Divider()
            if editable { tools }
            if s.rig.parameters.isEmpty {
                Text("Create parameters in Model to add animation tracks.")
                    .foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                GeometryReader { geometry in
                    ScrollView([.horizontal, .vertical]) {
                        LazyVStack(spacing: 0) {
                            ForEach(s.rig.parameters) { p in
                                row(p).frame(width: max(360, geometry.size.width * zoom))
                            }
                        }
                    }
                }
            }
        }
        .font(.subheadline)
        .frame(height: 200)
        .background(Color.panel)
        .onDisappear { s.playing = false }
        .task(id: s.playing) {
            guard s.playing else { return }
            let start = ProcessInfo.processInfo.systemUptime - (s.time >= end ? 0 : s.time)
            while s.playing && !Task.isCancelled {
                let elapsed = ProcessInfo.processInfo.systemUptime - start
                if !loop && elapsed >= end {
                    s.time = end
                    s.playing = false
                    return
                }
                let position = elapsed.truncatingRemainder(dividingBy: end)
                s.time = floor(position * fps) / fps
                try? await Task.sleep(nanoseconds: UInt64(1_000_000_000 / min(60, max(1, fps))))
            }
        }
    }

    private func seek(_ t: Double) {
        s.playing = false
        s.time = max(0, min(end, (t * fps).rounded() / fps))
    }

    private var transport: some View {
        HStack(spacing: 0) {
            Tool("Previous frame", "backward.frame.fill") { seek(s.time - 1 / fps) }
            Tool(s.playing ? "Pause" : "Play", s.playing ? "pause.fill" : "play.fill", s.playing) {
                s.playing.toggle()
            }.keyboardShortcut(.space, modifiers: [])
            Tool("Next frame", "forward.frame.fill") { seek(s.time + 1 / fps) }
            Tool("Loop", "repeat", loop) { loop.toggle() }
            Text("F \(Int((s.time * fps).rounded()))").monospacedDigit().frame(minWidth: 54)
            Slider(value: Binding(get: { min(s.time,end) }, set: { seek($0) }), in: 0...end)
                .accessibilityLabel("Scrub").padding(.horizontal, 8)
            Text(String(format: "%.2fs", s.time)).monospacedDigit()
            Menu {
                if editable {
                    ForEach([12, 15, 24, 25, 30, 48, 60], id: \.self) { rate in
                        Button("\(rate) fps") {
                            s.playing = false
                            s.checkpoint()
                            s.rig.fps = Double(rate)
                        }
                    }
                    Divider()
                    ForEach([1, 2, 3, 5, 10, 15, 30, 60], id: \.self) { length in
                        Button("\(length) seconds") {
                            s.playing = false
                            s.checkpoint()
                            s.rig.duration = Double(length)
                            s.time = min(s.time, end)
                        }.disabled(s.rig.parameters.contains { ($0.keys.last?.time ?? 0) > Double(length) })
                    }
                    Divider()
                }
                ForEach([1, 2, 4, 8], id: \.self) { factor in
                    Button("Zoom ×\(factor)") { zoom = Double(factor) }
                }
            } label: {
                Text(String(format: "%.1fs · %.0f fps", end, fps))
                    .frame(minHeight: 44).padding(.horizontal, 12)
            }
        }.padding(.horizontal, 6)
    }

    private var tools: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                if let p = track {
                    let value = p.sample(time: s.time)
                    Text(p.name).lineLimit(1).frame(width: 124, alignment: .leading)
                    Slider(value: Binding(get: { value }, set: { v in
                        if !editing { s.playing = false; s.checkpoint(); editing = true }
                        s.rig.setKey(parameter: p.id, time: s.time, value: v)
                    }), in: p.min...p.max, onEditingChanged: { active in
                        if !active { editing = false; s.dirty() }
                    }).frame(width: 135).accessibilityLabel("Key value")
                    Button {
                        s.playing = false
                        frameText = String(Int((s.time * fps).rounded()))
                        valueText = String(value)
                        showNumbers = true
                    } label: {
                        Text(String(format: "%.2f", value)).monospacedDigit().frame(width: 62, height: 44)
                    }
                    .accessibilityLabel("Edit frame and value")
                    .popover(isPresented: $showNumbers) { numbers(p) }
                    Tool("Set key", "diamond.fill", key != nil) {
                        s.playing = false; s.checkpoint()
                        s.rig.setKey(parameter: p.id, time: s.time, value: value)
                    }
                    Tool("Delete key", "trash") {
                        guard let i = s.parameter, let k = key else { return }
                        s.playing = false; s.checkpoint()
                        s.rig.parameters[i].keys.removeAll { $0.id == k.id }
                    }.disabled(key == nil)
                    Menu {
                        ForEach(Curve.allCases, id: \.rawValue) { curve in
                            Button(curve.rawValue) { update { $0.curve = curve } }
                        }
                    } label: {
                        Label(key?.curve.rawValue ?? "Curve", systemImage: "point.topleft.down.curvedto.point.bottomright.up")
                            .frame(minHeight: 44).padding(.horizontal, 8)
                    }.disabled(key == nil)
                    Tool("Copy key", "doc.on.doc") { copied = key }.disabled(key == nil)
                    Tool("Paste key", "doc.on.clipboard") {
                        guard let sample = copied else { return }
                        s.playing = false; s.checkpoint()
                        s.rig.setKey(parameter: p.id, time: s.time, value: sample.value)
                        update(checkpoint: false) { k in
                            k.curve = sample.curve; k.c1 = sample.c1; k.c2 = sample.c2
                        }
                    }.disabled(copied == nil)
                    if let k = key, k.curve == .bezier {
                        handle(1, k.c1)
                        handle(2, k.c2)
                    }
                } else {
                    Text("Select a parameter track to edit keys").foregroundStyle(.secondary)
                }
            }.padding(.horizontal, 12)
        }.frame(height: 44)
    }

    private func numbers(_ p: Parameter) -> some View {
        let frame = Int(frameText) ?? -1
        let value = Double(valueText.replacingOccurrences(of: ",", with: ".")) ?? .nan
        let destination = Double(frame) / fps
        let moving = key != nil
        let occupied = p.keys.contains { abs($0.time - destination) < 1e-8 && $0.id != key?.id }
        return VStack(alignment: .leading, spacing: 12) {
            Text(moving ? "Edit key" : "New key").font(.headline)
            LabeledContent("Frame") {
                TextField("Frame", text: $frameText).keyboardType(.numberPad)
            }
            LabeledContent("Value") {
                TextField("Value", text: $valueText).keyboardType(.numbersAndPunctuation)
            }
            if occupied { Text("That frame already has a key.").foregroundStyle(.orange) }
            HStack {
                Button("Cancel") { showNumbers = false }
                Spacer()
                Button("Apply") {
                    guard let i = s.rig.parameters.firstIndex(where: { $0.id == p.id }) else { return }
                    s.checkpoint()
                    if moving {
                        update(checkpoint: false) { k in k.time = destination; k.value = value }
                        s.rig.parameters[i].keys.sort { $0.time < $1.time }
                    } else {
                        s.rig.setKey(parameter: p.id, time: destination, value: value)
                    }
                    s.time = destination
                    showNumbers = false
                }.buttonStyle(.borderedProminent)
                 .disabled(occupied || frame < 0 || destination > end || !(p.min...p.max).contains(value))
            }
        }
        .textFieldStyle(.roundedBorder)
        .frame(width: 260)
        .padding()
    }

    private func handle(_ number: Int, _ value: Double) -> some View {
        HStack {
            Text("C\(number)")
            Slider(value: Binding(get: { value }, set: { v in
                update(checkpoint: !editing) { k in
                    if number == 1 { k.c1 = v } else { k.c2 = v }
                }
                editing = true
            }), in: -1...2, onEditingChanged: { active in
                if !active { editing = false; s.dirty() }
            }).frame(width: 96)
        }
    }

    private func update(checkpoint: Bool = true, _ edit: (inout Key) -> Void) {
        guard let i = s.parameter, let k = key, let j = s.rig.parameters[i].keys.firstIndex(where: { $0.id == k.id }) else { return }
        s.playing = false
        if checkpoint { s.checkpoint() }
        edit(&s.rig.parameters[i].keys[j])
    }

    private func row(_ p: Parameter) -> some View {
        let selected = p.id == s.axis
        return HStack(spacing: 0) {
            Button {
                s.axis = p.id
            } label: {
                HStack {
                    Text(p.name).lineLimit(1)
                    Spacer()
                    Text(String(format: "%.2f", p.sample(time: s.time)))
                        .monospacedDigit().foregroundStyle(.secondary)
                }.frame(width: 182, height: 44).contentShape(Rectangle())
            }.buttonStyle(.plain)
            Divider().padding(.horizontal, 10)
            GeometryReader { geometry in
                let width = max(1, geometry.size.width)
                let time = s.time
                let duration = end
                Canvas { context, size in
                    func y(_ v: Double) -> Double {
                        36 - 28 * (v - p.min) / max(0.000001, p.max - p.min)
                    }
                    let ticks = min(120, max(1, Int(duration)))
                    for mark in 0...ticks {
                        let x = width * Double(mark) / duration
                        context.fill(Path(CGRect(x: x, y: 0, width: 1, height: 44)),
                                     with: .color(.white.opacity(0.09)))
                    }
                    var path = Path()
                    let count = min(1500, max(32, Int(width / 3)))
                    for i in 0...count {
                        let t = Double(i) / Double(count)
                        let point = CGPoint(x: t * width, y: y(p.sample(time: t * duration)))
                        if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
                    }
                    let color = selected ? Color.mintInk : Color.gray
                    context.stroke(path, with: .color(color), lineWidth: 1.25)
                    for k in p.keys {
                        let x = width * k.time / duration, cy = y(k.value)
                        var diamond = Path()
                        diamond.move(to: CGPoint(x: x, y: cy - 6))
                        diamond.addLine(to: CGPoint(x: x + 6, y: cy))
                        diamond.addLine(to: CGPoint(x: x, y: cy + 6))
                        diamond.addLine(to: CGPoint(x: x - 6, y: cy))
                        diamond.closeSubpath()
                        context.fill(diamond, with: .color(abs(k.time - time) < 1e-8 ? .white : color))
                    }
                    let cursor = CGRect(x: width * time / duration, y: 0, width: 1.5, height: 44)
                    context.fill(Path(cursor), with: .color(.orange))
                }
                .contentShape(Rectangle())
                .onTapGesture { point in
                    s.axis = p.id
                    s.playing = false
                    let t = point.x / width * duration
                    if let nearest = p.keys.min(by: { abs($0.time - t) < abs($1.time - t) }),
                       abs(nearest.time - t) * width / duration <= 14 {
                        s.time = min(end, max(0, nearest.time))
                    } else {
                        seek(t)
                    }
                }
            }
        }.padding(.horizontal, 12).frame(height: 44)
        .background(selected ? Color.mintInk.opacity(0.09) : Color.graphite)
        .overlay(alignment: .bottom) { Divider() }
    }
}
