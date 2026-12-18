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
        }
        return result
    }
    public func needsReload(comparedTo old: WidgetSnapshot?, at date: Date) -> Bool {
        guard let old else { return true }
        return state.player != old.state.player || state.title != old.state.title
            || state.artist != old.state.artist || state.album != old.state.album
            || artworkFile != old.artworkFile || state.duration != old.state.duration
            || state.isPlaying != old.state.isPlaying || state.available != old.state.available
            || abs(state.elapsed(at: date) - old.state.elapsed(at: date)) > 3
            || date.timeIntervalSince(old.publishedAt) >= 120
    }
}
