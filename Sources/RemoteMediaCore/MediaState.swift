import Foundation

public struct MediaState: Codable, Equatable, Sendable {
    public var player: String
    public var title: String
    public var artist: String
    public var album: String
    public var artworkURL: String
    public var position: Double
    public var duration: Double
    public var isPlaying: Bool
    public var canSeek: Bool
    public var sampledAt: Date
    public var available: Bool
    public var volume: Int?
    // Optional fields keep existing app/widget JSON snapshots readable.
    public var canResume: Bool?
    public var isResuming: Bool?
    public var statusMessage: String?
    public var deviceID: String?
    var deviceName: String?
    public var nativeVolume: Bool?

    public func canAdjustVolume(_ command: MediaCommand) -> Bool {
        guard available, isResuming != true, command == .volumeUp || command == .volumeDown else { return false }
        // Android clamps relative actions. A reported 0% can still mean 1/120.
        if nativeVolume == true { return true }
        guard let volume else { return false }
        return command == .volumeUp ? volume < 100 : volume > 0
    }

    public var canPlay: Bool { (available || canResume == true) && isResuming != true }
    public var controlStatus: String {
        if isResuming == true { return "Resuming…" }
        if let statusMessage { return statusMessage }
        if available { return isPlaying ? "Playing on Android" : "Paused on Android" }
        return canResume == true ? "Press Play to resume" : "Device disconnected"
    }

    public init(inactivePlayer: String, previous: MediaState? = nil, canResume: Bool, now: Date = Date()) {
        let old = previous?.player == inactivePlayer ? previous : nil
        player = inactivePlayer
        title = old?.title ?? ""
        artist = old?.artist ?? ""
        album = old?.album ?? ""
        artworkURL = old?.artworkURL ?? ""
        position = old?.elapsed(at: now) ?? 0
        duration = old?.duration ?? 0
        isPlaying = false
        canSeek = false
        sampledAt = now
        available = false
        volume = nil
        self.canResume = canResume
        if !canResume { statusMessage = "No active \(inactivePlayer) session. Start playback on Android." }
    }

    public init(properties: [String: String], now: Date = Date()) throws {
        guard let player = properties["player"], !player.isEmpty,
              let position = Double(properties["position"] ?? ""),
              let duration = Double(properties["length"] ?? ""),
              let playing = properties["isPlaying"], ["true", "false"].contains(playing),
              position.isFinite, duration.isFinite, position >= 0, duration >= 0 else {
            throw BridgeError.unavailable("No active media session. Start playback on Android, then reconnect.")
        }
        self.player = player
        title = properties["title"] ?? ""
        artist = properties["artist"] ?? ""
        album = properties["album"] ?? ""
        artworkURL = properties["localAlbumArtUrl"] ?? ""
        self.position = position / 1000
        self.duration = duration / 1000
        isPlaying = playing == "true"
        canSeek = properties["canSeek"] == "true" && duration > 0
        sampledAt = now
        available = true
        volume = Int(properties["volume"] ?? "").flatMap { (0...100).contains($0) ? $0 : nil }
    }

    public func elapsed(at date: Date) -> Double {
        let advance = isPlaying && available ? max(0, date.timeIntervalSince(sampledAt)) : 0
        let result = max(0, position + advance)
        return duration > 0 ? min(duration, result) : result
    }
}

public struct ConnectionSettings: Codable, Equatable, Sendable {
    public var deviceID = ""
    public var player = "Symfonium"
    public var dbusExecutable = "/opt/homebrew/bin/dbus-send"
    public var busAddress = ""
    public var resumeWithMacroDroid: Bool?
    public var macroVolumeDeviceID: String?
    public var usesMacroVolume: Bool { !deviceID.isEmpty && macroVolumeDeviceID == deviceID }
    public var sessionResumeEnabled: Bool { resumeWithMacroDroid == true && player == "Symfonium" }
    public init() {}
}

public struct RemoteDevice: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
}

public enum MediaCommand: String, Codable, Sendable {
    case play = "Play", pause = "Pause", next = "Next", previous = "Previous"
    case volumeDown = "VolumeDown", volumeUp = "VolumeUp"
}

public enum BridgeError: LocalizedError {
    case unavailable(String)
    public var errorDescription: String? {
        switch self { case .unavailable(let message): return message }
    }
}

public protocol MediaBridge: Sendable {
    func discover(settings: ConnectionSettings) async throws -> [RemoteDevice]
    func read(settings: ConnectionSettings) async throws -> MediaState
    func send(_ command: MediaCommand, settings: ConnectionSettings) async throws
    func seek(to seconds: Double, settings: ConnectionSettings) async throws
}

public enum VolumeStep {
    // KDE Connect Android rounds writes to a hardware index, then truncates
    // reads to a percentage. Only send the first request that moves the display.
    static func plan(current: Int, command: MediaCommand, deviceName: String?) -> (request: Int, expected: Int)? {
        let next = target(current: current, command: command)
        guard next != current else { return nil }
        guard deviceName == "FiiO R9" else { return (next, next) }
        let direction = next - current
        for request in [next, next + direction] where (0...100).contains(request) {
            let index = (request * 120 + 50) / 100
            let reported = index * 100 / 120
            if (reported - current) * direction > 0 { return (request, reported) }
        }
        return nil
    }

    public static func target(current: Int, command: MediaCommand) -> Int {
        let delta = command == .volumeUp ? 1 : command == .volumeDown ? -1 : 0
        return min(100, max(0, current + delta))
    }
}
