import Foundation

// A future widget supplies a provisioned App Group identifier to this same store.
// The development app uses Application Support; no unprovisioned entitlement is assumed.
public struct SharedStore: Sendable {
    public let directory: URL
    public init(directory: URL? = nil) {
        self.directory = directory ?? FileManager.default.urls(for: .applicationSupportDirectory,
            in: .userDomainMask)[0].appendingPathComponent("RemoteMedia", isDirectory: true)
    }
    public func settings() -> ConnectionSettings {
        (try? read(ConnectionSettings.self, name: "connection.json")) ?? ConnectionSettings()
    }
    public func save(settings: ConnectionSettings) throws { try write(settings, name: "connection.json") }
    public func save(state: MediaState) throws { try write(state, name: "playback.json") }
    public func snapshot() -> MediaState? { try? read(MediaState.self, name: "playback.json") }
    private func read<T: Decodable>(_ type: T.Type, name: String) throws -> T {
        try JSONDecoder().decode(type, from: Data(contentsOf: directory.appendingPathComponent(name)))
    }
    private func write<T: Encodable>(_ value: T, name: String) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: directory.appendingPathComponent(name), options: .atomic)
    }
}
