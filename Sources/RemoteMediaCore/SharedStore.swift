import Foundation
import CryptoKit

public struct SharedStore: Sendable {
    public let directory: URL
    public static var legacyDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("RemoteMedia", isDirectory: true)
    }
    public init(directory: URL? = nil) {
        if let directory { self.directory = directory }
        else if let group = Bundle.main.object(forInfoDictionaryKey: "RemoteMediaAppGroup") as? String,
                let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) {
            self.directory = container.appendingPathComponent("RemoteMedia", isDirectory: true)
        } else { self.directory = Self.legacyDirectory }
    }
    public func migrateLegacySettingsIfNeeded() throws {
        guard directory != Self.legacyDirectory,
              !FileManager.default.fileExists(atPath: directory.appendingPathComponent("connection.json").path),
              let data = try? Data(contentsOf: Self.legacyDirectory.appendingPathComponent("connection.json")) else { return }
        let settings = try JSONDecoder().decode(ConnectionSettings.self, from: data)
        try save(settings: settings)
    }
    public func settings() -> ConnectionSettings {
        (try? read(ConnectionSettings.self, name: "connection.json")) ?? ConnectionSettings()
    }
    public func save(settings: ConnectionSettings) throws { try write(settings, name: "connection.json") }
    public func save(state: MediaState) throws { try write(state, name: "playback.json") }
    public func snapshot() -> MediaState? { try? read(MediaState.self, name: "playback.json") }
    public func widgetSnapshot() -> WidgetSnapshot? { try? read(WidgetSnapshot.self, name: "widget.json") }

    // Only the host calls this: the extension never reads KDE Connect's cache.
    @discardableResult
    public func publishWidget(state: MediaState, now: Date = Date()) throws -> WidgetSnapshot {
        let old = widgetSnapshot()
        var artworkFile: String?
        if old?.state.artworkURL == state.artworkURL, let file = old?.artworkFile,
           artworkURL(named: file) != nil { artworkFile = file }
        else if let url = URL(string: state.artworkURL), url.isFileURL,
                url.host == nil || url.host == "" || url.host == "localhost",
                let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                size <= 20_000_000, let bytes = try? Data(contentsOf: url), !bytes.isEmpty {
            let hash = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
            let name = hash + ".artwork"
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let target = directory.appendingPathComponent(name)
            if !FileManager.default.fileExists(atPath: target.path) { try bytes.write(to: target, options: .atomic) }
            artworkFile = name
        }
        let payload = WidgetSnapshot(state: state, artworkFile: artworkFile, publishedAt: now)
        try write(payload, name: "widget.json")
        // Retain recent artwork for timelines that WidgetKit has not reloaded yet.
        let keep = Set([artworkFile, old?.artworkFile].compactMap { $0 })
        for name in (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
            where name.hasSuffix(".artwork") && !keep.contains(name) {
            let url = directory.appendingPathComponent(name)
            if let modified = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
               now.timeIntervalSince(modified) > 86_400 {
                try? FileManager.default.removeItem(at: url)
            }
        }
        return payload
    }
    public func artworkURL(named name: String) -> URL? {
        guard name.range(of: "^[a-f0-9]{64}\\.artwork$", options: .regularExpression) != nil else { return nil }
        let url = directory.appendingPathComponent(name)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }
    private func read<T: Decodable>(_ type: T.Type, name: String) throws -> T {
        try JSONDecoder().decode(type, from: Data(contentsOf: directory.appendingPathComponent(name)))
    }
    private func write<T: Encodable>(_ value: T, name: String) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: directory.appendingPathComponent(name), options: .atomic)
    }
}
