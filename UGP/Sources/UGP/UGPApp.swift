import SwiftUI

enum EngineKind: String, Codable, CaseIterable, Identifiable {
    case webCore = "web_core"
    case ps2Core = "ps2_core"
    case unsupportedBinary = "unsupported_binary"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .webCore: return "Web / HTML5 Core"
        case .ps2Core: return "PS2 Core (Needs Native Bridge)"
        case .unsupportedBinary: return "APK / EXE (Info Only)"
        }
    }
}

struct GameEntry: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var platform: String
    var engine: EngineKind = .ps2Core
    var launchURL: String = ""
    var romFile: String?
    var coverFile: String?
}

protocol EmulatorCore {
    var name: String { get }
    func canLoad(romURL: URL) -> Bool
}

struct StubPS2Core: EmulatorCore {
    let name = "PS2 Native Bridge (Unlinked)"
    func canLoad(romURL: URL) -> Bool {
        ["iso", "chd", "bin", "cue"].contains(romURL.pathExtension.lowercased())
    }
}

@MainActor
final class PortalStore: ObservableObject {
    @Published var games: [GameEntry] = []

    private var docsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    private var gamesURL: URL { docsURL.appendingPathComponent("games.json") }
    var coversURL: URL { docsURL.appendingPathComponent("covers", isDirectory: true) }
    var romsURL: URL { docsURL.appendingPathComponent("roms", isDirectory: true) }

    init() {
        ensureDirectories()
        load()
    }

    func ensureDirectories() {
        try? FileManager.default.createDirectory(at: coversURL, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: romsURL, withIntermediateDirectories: true)
    }

    func load() {
        guard let data = try? Data(contentsOf: gamesURL),
              let decoded = try? JSONDecoder().decode([GameEntry].self, from: data) else {
            games = [GameEntry(title: "Sample PS2 ISO Slot", platform: "PS2", engine: .ps2Core)]
            save()
            return
        }
        games = decoded
    }

    func save() {
        guard let data = try? JSONEncoder().encode(games) else { return }
        try? data.write(to: gamesURL, options: .atomic)
    }
}

@main
struct UGPApp: App {
    @StateObject private var store = PortalStore()

    var body: some Scene {
        WindowGroup {
            ContentView().environmentObject(store)
        }
    }
}
