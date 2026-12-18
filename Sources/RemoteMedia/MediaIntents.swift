import AppIntents
import RemoteMediaCore
import WidgetKit

// AudioPlaybackIntent routes widget button execution to the host app process.
// The extension has no D-Bus or child-process execution path.
struct PlayRemoteMediaIntent: AudioPlaybackIntent {
    static var title: LocalizedStringResource = "Play Android Media"
    static var description = IntentDescription("Resume the configured Android media player through KDE Connect.")
    func perform() async throws -> some IntentResult {
        try await runCommand(.play)
        return .result()
    }
}
struct PauseRemoteMediaIntent: AudioPlaybackIntent {
    static var title: LocalizedStringResource = "Pause Android Media"
    func perform() async throws -> some IntentResult {
        try await runCommand(.pause)
        return .result()
    }
}
struct NextRemoteMediaIntent: AudioPlaybackIntent {
    static var title: LocalizedStringResource = "Next Android Track"
    func perform() async throws -> some IntentResult {
        try await runCommand(.next)
        return .result()
    }
}
struct PreviousRemoteMediaIntent: AudioPlaybackIntent {
    static var title: LocalizedStringResource = "Previous Android Track"
    func perform() async throws -> some IntentResult {
        try await runCommand(.previous)
        return .result()
    }
}
private func runCommand(_ command: MediaCommand) async throws {
    #if REMOTE_MEDIA_WIDGET
    throw BridgeError.unavailable("Open Remote Media to control Android playback.")
    #else
    let store = SharedStore()
    try store.migrateLegacySettingsIfNeeded()
    let bridge = KDEConnectBridge()
    let settings = store.settings()
    try await bridge.send(command, settings: settings)
    try await Task.sleep(for: .milliseconds(250))
    if let state = try? await bridge.read(settings: settings) {
        try store.save(state: state)
        try store.publishWidget(state: state)
    }
    WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshot.kind)
    #endif
}
