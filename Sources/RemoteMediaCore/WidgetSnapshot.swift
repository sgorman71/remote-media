import Foundation

public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public static let kind = "RemoteMediaWidget"
    public static let lifetime: TimeInterval = 300
    public var state: MediaState
    public var artworkFile: String?
    public var publishedAt: Date

    public init(state: MediaState, artworkFile: String? = nil, publishedAt: Date = Date()) {
        self.state = state
        self.artworkFile = artworkFile
        self.publishedAt = publishedAt
    }
    public var expiresAt: Date { publishedAt.addingTimeInterval(Self.lifetime) }
    public func displayState(at date: Date) -> MediaState {
        var result = state
        if date >= expiresAt {
            result.position = state.elapsed(at: expiresAt)
            result.sampledAt = expiresAt
            result.available = false
            result.canResume = false
            result.isResuming = false
            result.statusMessage = "Open from menu bar to reconnect"
        }
        return result
    }
    public func needsReload(comparedTo old: WidgetSnapshot?, at date: Date) -> Bool {
        guard let old else { return true }
        return state.player != old.state.player || state.title != old.state.title
            || state.artist != old.state.artist || state.album != old.state.album
            || artworkFile != old.artworkFile || state.duration != old.state.duration
            || state.nativeVolume != old.state.nativeVolume
            || state.volume != old.state.volume
            || state.isPlaying != old.state.isPlaying || state.available != old.state.available
            || state.canResume != old.state.canResume || state.isResuming != old.state.isResuming
            || state.statusMessage != old.state.statusMessage
            || abs(state.elapsed(at: date) - old.state.elapsed(at: date)) > 3
            || date.timeIntervalSince(old.publishedAt) >= 120
    }
}

// Coalesce a new track and its asynchronously transferred artwork into one reload.
// A bounded delay retains metadata responsiveness when artwork is unavailable.
public struct WidgetReloadPolicy: Sendable {
    public private(set) var lastReload: WidgetSnapshot?
    private var pendingTrack: String?
    private var pendingSince: Date?
    public init() {}
    public mutating func shouldReload(_ snapshot: WidgetSnapshot, at now: Date) -> Bool {
        let identity = [snapshot.state.title, snapshot.state.artist, snapshot.state.album].joined(separator: "\u{0}")
        if let old = lastReload {
            let oldIdentity = [old.state.title, old.state.artist, old.state.album].joined(separator: "\u{0}")
            if identity != oldIdentity && snapshot.state.available {
                if pendingTrack != identity { pendingTrack = identity; pendingSince = now }
                let artworkPending = snapshot.artworkFile == nil || snapshot.artworkFile == old.artworkFile
                if artworkPending && now.timeIntervalSince(pendingSince ?? now) < 0.8 { return false }
            }
        }
        guard snapshot.needsReload(comparedTo: lastReload, at: now) else { return false }
        lastReload = snapshot
        pendingTrack = nil
        pendingSince = nil
        return true
    }
}
