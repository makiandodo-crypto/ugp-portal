import SwiftUI
import UIKit
import UniformTypeIdentifiers
import PhotosUI

struct UGPGame: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var fileName: String
    var ext: String
    var favourite: Bool = false
    var lastPlayed: TimeInterval = 0
    var coverFileName: String? = nil
}

struct ContentView: View {
    @State private var games: [UGPGame] = []
    @State private var selectedID: UUID?
    @State private var showImporter = false
    @State private var pickerItem: PhotosPickerItem?

    private var docsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private var manifestURL: URL {
        docsURL.appendingPathComponent("games.json")
    }

    private var selectedGame: UGPGame? {
        games.first(where: { $0.id == selectedID }) ?? games.first
    }

    var body: some View {
        VStack(spacing: 18) {
            if let game = selectedGame {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 16) {
                        coverImage(for: game)
                            .frame(width: 110, height: 145)
                            .clipShape(RoundedRectangle(cornerRadius: 12))

                        VStack(alignment: .leading, spacing: 6) {
                            Text(game.ext.uppercased())
                                .font(.caption2.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.blue.opacity(0.3), in: Capsule())

                            Text(game.name)
                                .font(.title2.bold())
                                .lineLimit(2)

                            Text(game.ext.lowercased() == "apk"
                                 ? "Android package — not executable on iOS (metadata only)"
                                 : game.fileName)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack(spacing: 10) {
                        Button {
                            markPlayed(game)
                        } label: {
                            Label(game.ext.lowercased() == "apk" ? "INFO ONLY" : "MARK PLAYED", systemImage: "play.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.blue)

                        PhotosPicker(selection: $pickerItem, matching: .images) {
                            Label("Set Cover", systemImage: "photo")
                        }
                        .buttonStyle(.bordered)

                        Button {
                            toggleFav(game)
                        } label: {
                            Image(systemName: game.favourite ? "star.fill" : "star")
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding()
                .background(Color(red: 0.09, green: 0.12, blue: 0.20), in: RoundedRectangle(cornerRadius: 18))
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(games) { game in
                        VStack(alignment: .leading, spacing: 6) {
                            coverImage(for: game)
                                .frame(width: 120, height: 120)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            Text(game.name)
                                .font(.caption.bold())
                                .lineLimit(1)
                        }
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(Color(red: 0.11, green: 0.15, blue: 0.25))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14)
                                        .stroke(game.id == selectedGame?.id ? Color.cyan : Color.clear, lineWidth: 2)
                                )
                        )
                        .onTapGesture { selectedID = game.id }
                    }
                }
            }

            Button {
                showImporter = true
            } label: {
                Label("Import Game / ROM File", systemImage: "plus.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.purple)
        }
        .padding()
        .onAppear(perform: loadGames)
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.data, .item], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result {
                importFiles(urls)
            }
        }
        .onChange(of: pickerItem) { _, newItem in
            guard let newItem, let game = selectedGame else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    saveCover(data: data, for: game.id)
                }
            }
        }
    }

    @ViewBuilder
    private func coverImage(for game: UGPGame) -> some View {
        if let cover = game.coverFileName {
            let url = docsURL.appendingPathComponent("covers").appendingPathComponent(cover)
            if let uiImage = UIImage(contentsOfFile: url.path) {
                Image(uiImage: uiImage).resizable().scaledToFill()
            } else {
                fallbackTile(game)
            }
        } else {
            fallbackTile(game)
        }
    }

    private func fallbackTile(_ game: UGPGame) -> some View {
        LinearGradient(colors: [.blue, .purple.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay(Text(game.ext.uppercased()).font(.headline.bold()))
    }

    private func loadGames() {
        if let data = try? Data(contentsOf: manifestURL),
           let decoded = try? JSONDecoder().decode([UGPGame].self, from: data) {
            games = decoded
            selectedID = decoded.first?.id
        }
    }

    private func saveGames() {
        if let data = try? JSONEncoder().encode(games) {
            try? data.write(to: manifestURL, options: .atomic)
        }
    }

    private func importFiles(_ urls: [URL]) {
        for url in urls {
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            let ext = url.pathExtension.lowercased()
            let title = url.deletingPathExtension().lastPathComponent.replacingOccurrences(of: "_", with: " ")
            let entry = UGPGame(name: title, fileName: url.lastPathComponent, ext: ext)
            games.append(entry)
            selectedID = entry.id
        }
        saveGames()
    }

    private func saveCover(data: Data, for id: UUID) {
        guard let idx = games.firstIndex(where: { $0.id == id }) else { return }
        let coversDir = docsURL.appendingPathComponent("covers", isDirectory: true)
        try? FileManager.default.createDirectory(at: coversDir, withIntermediateDirectories: true)
        let fileName = "\(id.uuidString).jpg"
        let dest = coversDir.appendingPathComponent(fileName)
        try? data.write(to: dest, options: .atomic)
        games[idx].coverFileName = fileName
        saveGames()
    }

    private func toggleFav(_ game: UGPGame) {
        guard let idx = games.firstIndex(where: { $0.id == game.id }) else { return }
        games[idx].favourite.toggle()
        saveGames()
    }

    private func markPlayed(_ game: UGPGame) {
        guard let idx = games.firstIndex(where: { $0.id == game.id }) else { return }
        games[idx].lastPlayed = Date().timeIntervalSince1970
        saveGames()
    }
}
