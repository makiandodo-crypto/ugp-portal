import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import WebKit
import UIKit

struct ContentView: View {
    @EnvironmentObject private var store: PortalStore
    @State private var activeGame: GameEntry?
    @State private var showingAdd = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.games) { game in
                    HStack(spacing: 12) {
                        coverThumbnail(for: game)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(game.title).font(.headline)
                            Text("\(game.platform) • \(game.engine.label)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Run") { activeGame = game }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
            .navigationTitle("UGP Runner")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add") { showingAdd = true }
                }
            }
            .sheet(item: $activeGame) { game in EmulatorHostView(game: game) }
            .sheet(isPresented: $showingAdd) { AddGameView() }
        }
    }

    @ViewBuilder
    private func coverThumbnail(for game: GameEntry) -> some View {
        if let name = game.coverFile,
           let img = UIImage(contentsOfFile: store.coversURL.appendingPathComponent(name).path) {
            Image(uiImage: img)
                .resizable()
                .scaledToFill()
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        } else {
            RoundedRectangle(cornerRadius: 8)
                .fill(.quaternary)
                .frame(width: 52, height: 52)
                .overlay(Image(systemName: "gamecontroller"))
        }
    }
}

struct EmulatorHostView: View {
    let game: GameEntry
    @EnvironmentObject private var store: PortalStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                switch game.engine {
                case .webCore:
                    if let url = URL(string: game.launchURL), !game.launchURL.isEmpty {
                        WebRunnerView(url: url)
                    } else {
                        statusCard("Missing URL", "Add a valid Web/HTML5 URL to run this entry.")
                    }
                case .ps2Core:
                    let core = StubPS2Core()
                    let romStatus = game.romFile ?? "No ROM attached"
                    let supported = game.romFile.map {
                        core.canLoad(romURL: store.romsURL.appendingPathComponent($0))
                    } ?? false
                    statusCard(
                        supported ? "PS2 Core Ready (Stub)" : "Attach a PS2 Image",
                        "Core: \(core.name)\nFile: \(romStatus)\n\nLink a native PS2 library in Xcode/CI for real emulation."
                    )
                case .unsupportedBinary:
                    statusCard("Unsupported Binary", "iOS cannot run \(game.platform) executables directly inside UGP.")
                }
            }
            .navigationTitle(game.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Close") { dismiss() } }
            }
        }
    }

    private func statusCard(_ title: String, _ message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "cpu").font(.largeTitle)
            Text(title).font(.headline)
            Text(message).multilineTextAlignment(.center).foregroundStyle(.secondary).padding(.horizontal)
        }
    }
}

struct WebRunnerView: UIViewRepresentable {
    let url: URL
    func makeUIView(context: Context) -> WKWebView {
        let webView = WKWebView()
        webView.load(URLRequest(url: url))
        return webView
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct AddGameView: View {
    @EnvironmentObject private var store: PortalStore
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var platform = "PS2"
    @State private var engine: EngineKind = .ps2Core
    @State private var launchURL = "https://"
    @State private var pickerItem: PhotosPickerItem?
    @State private var coverFile: String?
    @State private var romFile: String?
    @State private var showingROMPicker = false

    var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: $title)
                TextField("Platform", text: $platform)
                Picker("Runtime", selection: $engine) {
                    ForEach(EngineKind.allCases) { kind in Text(kind.label).tag(kind) }
                }
                if engine == .webCore {
                    TextField("Core / Game URL", text: $launchURL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                } else if engine == .ps2Core {
                    Button(romFile == nil ? "Pick PS2 ROM (.iso/.chd)" : "ROM: \(romFile!)") {
                        showingROMPicker = true
                    }
                }
                PhotosPicker("Pick Cover", selection: $pickerItem, matching: .images)
            }
            .navigationTitle("Add Entry")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let entry = GameEntry(
                            title: title.isEmpty ? "Untitled" : title,
                            platform: platform.isEmpty ? "PS2" : platform,
                            engine: engine,
                            launchURL: launchURL,
                            romFile: romFile,
                            coverFile: coverFile
                        )
                        store.games.append(entry)
                        store.save()
                        dismiss()
                    }
                }
            }
            .fileImporter(isPresented: $showingROMPicker, allowedContentTypes: [.data, .item], allowsMultipleSelection: false) { result in
                guard case .success(let urls) = result, let src = urls.first else { return }
                let accessing = src.startAccessingSecurityScopedResource()
                defer { if accessing { src.stopAccessingSecurityScopedResource() } }
                let destName = "\(UUID().uuidString)-\(src.lastPathComponent)"
                let dest = store.romsURL.appendingPathComponent(destName)
                if (try? FileManager.default.copyItem(at: src, to: dest)) != nil { romFile = destName }
            }
            .onChange(of: pickerItem) { _, newItem in
                Task {
                    guard let data = try? await newItem?.loadTransferable(type: Data.self),
                          let image = UIImage(data: data),
                          let jpeg = image.jpegData(compressionQuality: 0.85) else { return }
                    let filename = "\(UUID().uuidString).jpg"
                    let dest = store.coversURL.appendingPathComponent(filename)
                    try? jpeg.write(to: dest, options: .atomic)
                    coverFile = filename
                }
            }
        }
    }
}
