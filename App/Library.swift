import SwiftUI
import RigCore

private actor GalleryReader {
    static let shared = GalleryReader()

    func preview(_ path: URL) throws -> (CGImage, String) {
        try Task.checkCancellation()
        let rig = try ProjectFile.load(path)
        try Task.checkCancellation()
        let image = try RigSurface.thumbnail(rig: rig)
        return (image, "\(rig.width) × \(rig.height)  ·  \(rig.layers.count) layers")
    }
}

private struct Cover: View {
    let path: URL
    @State private var thumbnail: CGImage?
    @State private var info = "Loading…"

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                Color.raised
                if let thumbnail {
                    Image(decorative: thumbnail, scale: 1).resizable().scaledToFit()
                } else {
                    Image(systemName: "square.stack.3d.up").font(.title2).foregroundStyle(.secondary)
                }
            }.frame(height: 120)
            Text(path.deletingPathExtension().lastPathComponent)
                .lineLimit(1).truncationMode(.middle).font(.headline)
            Text(info).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
        .contentShape(Rectangle())
        .task(id: path) {
            do {
                let result = try await GalleryReader.shared.preview(path)
                try Task.checkCancellation()
                (thumbnail, info) = result
            } catch {
                if !Task.isCancelled { info = "Preview unavailable" }
            }
        }
    }
}

struct Library: View {
    @ObservedObject var s: Studio
    @Environment(\.dismiss) private var dismiss
    @State private var items: [URL] = []
    @State private var bin = false
    @State private var search = ""
    @State private var title = ""
    @State private var width = "2048"
    @State private var height = "2048"
    @State private var editName: URL?
    @State private var naming = false
    @State private var error: String?
    private let fm = FileManager.default
    private var trash: URL { s.folder.appendingPathComponent("Recently Deleted", isDirectory: true) }
    private var examples: [URL] { Bundle.main.urls(forResourcesWithExtension: "rigforge", subdirectory: nil) ?? [] }
    private var filtered: [URL] { items.filter { search.isEmpty || $0.lastPathComponent.localizedCaseInsensitiveContains(search) } }
    private var saving: Bool { s.status == "Saving…" || s.busy }
    private var validSize: Bool {
        [width,height].allSatisfy { (1...4096).contains(Int($0) ?? 0) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Picker("Collection", selection: $bin) {
                        Text("Recent").tag(false)
                        Text("Recently deleted").tag(true)
                    }.pickerStyle(.segmented)
                    if filtered.isEmpty {
                        Text(search.isEmpty ? (bin ? "No deleted projects" : "Create a canvas or open a sample below.") : "No matching projects")
                            .foregroundStyle(.secondary).padding(.vertical, 12)
                    }
                    grid(filtered, sample: false)
                    if !bin && !examples.isEmpty && search.isEmpty {
                        Text("Examples").font(.title3.bold())
                        grid(examples, sample: true)
                    }
                }.padding(20)
            }
            .background(Color.graphite)
            .navigationTitle("Projects")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, prompt: "Find a project")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        editName = nil
                        title = ""
                        naming = true
                    } label: { Label("New canvas", systemImage: "plus") }
                    .disabled(saving || s.status == "Save failed")
                }
            }
            .onAppear {
                s.playing = false
                if s.status == "Edited" { s.save() }
                reload()
            }
            .onChange(of: bin) { reload() }
            .onChange(of: s.status) {
                reload()
                if s.status == "Save failed" { error = s.message ?? s.status }
            }
            .sheet(isPresented: $naming) { nameForm }
            .alert("Project error", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK") { error = nil }
            } message: { Text(error ?? "") }
        }
    }

    private var nameForm: some View {
        NavigationStack {
            Form {
                TextField("Untitled", text: $title)
                if editName == nil {
                    Section("Pixels · 1 to 4096 per side") {
                        LabeledContent("Width") { TextField("Width", text: $width) }
                        LabeledContent("Height") { TextField("Height", text: $height) }
                    }.keyboardType(.numberPad).multilineTextAlignment(.trailing)
                }
            }
            .navigationTitle(editName == nil ? "New canvas" : "Rename")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { naming = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(editName == nil ? "Create" : "Save") {
                        naming = false
                        if let old = editName {
                            if title != old.deletingPathExtension().lastPathComponent {
                                move(old, to: s.newURL(title))
                            }
                        } else if let w = Int(width), let h = Int(height) {
                            var rig = Rig()
                            rig.width = w
                            rig.height = h
                            s.install(rig, at: s.newURL(title))
                            dismiss()
                        }
                    }.disabled((editName == nil && !validSize) || saving || s.status == "Save failed")
                }
            }
        }.presentationDetents([.medium, .large])
    }

    private func grid(_ urls: [URL], sample: Bool) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 16)], spacing: 18) {
            ForEach(urls, id: \.self) { path in
                VStack(spacing: 0) {
                    Button {
                        if bin {
                            move(path, to: s.newURL(path.deletingPathExtension().lastPathComponent))
                        } else {
                            if s.url != path { s.open([path]) }
                            dismiss()
                        }
                    } label: { Cover(path: path) }
                    .accessibilityIdentifier(sample ? "OpenExample" : path.lastPathComponent)
                    .buttonStyle(.plain)
                    HStack {
                        if bin {
                            Button("Restore") { move(path, to: s.newURL(path.deletingPathExtension().lastPathComponent)) }
                        } else if sample {
                            Text("Open a copy")
                        } else {
                            if path == s.url { Text("Current").foregroundStyle(Color.mintInk) }
                            Spacer()
                            ShareLink(item: path) { Image(systemName: "square.and.arrow.up").frame(width: 44,height: 44) }
                            Menu {
                                Button("Rename") {
                                    editName = path
                                    title = path.deletingPathExtension().lastPathComponent
                                    naming = true
                                }
                                Button("Duplicate") {
                                    do {
                                        try fm.copyItem(at: path, to: s.newURL(path.deletingPathExtension().lastPathComponent + " copy"))
                                        reload()
                                    } catch { self.error = error.localizedDescription }
                                }
                                if fm.fileExists(atPath: ProjectFile.backup(path).path) {
                                    Button("Open previous save as copy") {
                                        s.open([ProjectFile.backup(path)])
                                        dismiss()
                                    }
                                }
                                Button("Move to Recently Deleted", role: .destructive) {
                                    let destination = trash.appendingPathComponent(path.lastPathComponent)
                                    move(path, to: fm.fileExists(atPath: destination.path)
                                        ? trash.appendingPathComponent("\(UUID().uuidString.prefix(6)) \(path.lastPathComponent)") : destination)
                                }
                            } label: { Image(systemName: "ellipsis").frame(width: 44,height: 44) }
                            .accessibilityLabel("Project actions")
                        }
                    }.font(.subheadline).frame(minHeight: 44)
                }.disabled(saving || s.status == "Save failed")
            }
        }
    }

    private func reload() {
        do {
            try fm.createDirectory(at: trash, withIntermediateDirectories: true)
            let urls = try fm.contentsOfDirectory(at: bin ? trash : s.folder, includingPropertiesForKeys: [.contentModificationDateKey])
            func modified(_ path: URL) -> Date {
                (try? path.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            }
            items = urls.filter { $0.pathExtension == "rigforge" }.sorted { modified($0) > modified($1) }
        } catch { self.error = error.localizedDescription }
    }

    private func move(_ source: URL, to destination: URL) {
        do {
            try fm.moveItem(at: source, to: destination)
            if source == s.url {
                if destination.deletingLastPathComponent().standardizedFileURL == trash.standardizedFileURL {
                    s.install(Rig(), at: s.newURL("Untitled"))
                } else {
                    s.url = destination
                }
            }
            if fm.fileExists(atPath: ProjectFile.backup(source).path) {
                try fm.moveItem(at: ProjectFile.backup(source), to: ProjectFile.backup(destination))
            }
        } catch { self.error = error.localizedDescription }
        reload()
    }
}
