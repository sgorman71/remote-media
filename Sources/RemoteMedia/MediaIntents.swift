import AppIntents
import RemoteMediaCore
import WidgetKit

// Non-control widget areas must consume taps instead of launching the host.
// A plain AppIntent can execute entirely in the extension, with no window effect.
struct IgnoreWidgetTapIntent: AppIntent {
    static var openAppWhenRun: Bool { false }
    static var isDiscoverable: Bool { false }
    static var title: LocalizedStringResource = "Widget Background"
    func perform() async throws -> some IntentResult { .result() }
}

// AudioPlaybackIntent routes widget button execution to the host app process.
// The extension has no D-Bus or child-process execution path.
struct PlayRemoteMediaIntent: AudioPlaybackIntent {
    static var openAppWhenRun: Bool { false }
    static var title: LocalizedStringResource = "Play Android Media"
    static var description = IntentDescription("Resume the configured Android media player through KDE Connect.")
    func perform() async throws -> some IntentResult {
        try await runCommand(.play)
        return .result()
    }
}
struct PauseRemoteMediaIntent: AudioPlaybackIntent {
    static var openAppWhenRun: Bool { false }
    static var title: LocalizedStringResource = "Pause Android Media"
    func perform() async throws -> some IntentResult {
        try await runCommand(.pause)
        return .result()
    }
}
struct NextRemoteMediaIntent: AudioPlaybackIntent {
    static var openAppWhenRun: Bool { false }
    static var title: LocalizedStringResource = "Next Android Track"
    func perform() async throws -> some IntentResult {
        try await runCommand(.next)
        return .result()
    }
}
struct PreviousRemoteMediaIntent: AudioPlaybackIntent {
    static var openAppWhenRun: Bool { false }
    static var title: LocalizedStringResource = "Previous Android Track"
    func perform() async throws -> some IntentResult {
        try await runCommand(.previous)
        return .result()
    }
}
struct VolumeDownRemoteMediaIntent: AudioPlaybackIntent {
    static var openAppWhenRun: Bool { false }
    static var title: LocalizedStringResource = "Lower Android Volume"
    func perform() async throws -> some IntentResult {
        try await runCommand(.volumeDown)
        return .result()
    }
}
struct VolumeUpRemoteMediaIntent: AudioPlaybackIntent {
    static var openAppWhenRun: Bool { false }
    static var title: LocalizedStringResource = "Raise Android Volume"
    func perform() async throws -> some IntentResult {
        try await runCommand(.volumeUp)
        return .result()
    }
}
private func runCommand(_ command: MediaCommand) async throws {
    #if REMOTE_MEDIA_WIDGET
    throw BridgeError.unavailable("Open Remote Media from the menu bar to control Android playback.")
    #else
    let store = SharedStore()
    try store.migrateLegacySettingsIfNeeded()
    // Return as soon as the host owns the press. Remote acknowledgement and
    // artwork refresh must not keep the widget button's intent in flight.
    let queue = await HostServices.widgetCommands
    await queue.enqueue(command, settings: store.settings())
    #endif
}
