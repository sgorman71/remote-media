import AppIntents
import RemoteMediaCore

// Reusable command entry points for a future WidgetKit extension and Shortcuts.
// The extension will share a provisioned App Group store with the host app.
struct PlayRemoteMediaIntent: AppIntent {
    static var title: LocalizedStringResource = "Play Android Media"
    static var description = IntentDescription("Resume the configured Android media player through KDE Connect.")
    func perform() async throws -> some IntentResult {
        try await runCommand(.play)
        return .result()
    }
}
struct PauseRemoteMediaIntent: AppIntent {
    static var title: LocalizedStringResource = "Pause Android Media"
    func perform() async throws -> some IntentResult {
        try await runCommand(.pause)
        return .result()
    }
}
struct NextRemoteMediaIntent: AppIntent {
    static var title: LocalizedStringResource = "Next Android Track"
    func perform() async throws -> some IntentResult {
        try await runCommand(.next)
        return .result()
    }
}
struct PreviousRemoteMediaIntent: AppIntent {
    static var title: LocalizedStringResource = "Previous Android Track"
    func perform() async throws -> some IntentResult {
        try await runCommand(.previous)
        return .result()
    }
}
private func runCommand(_ command: MediaCommand) async throws {
    let store = SharedStore()
    let bridge = KDEConnectBridge()
    let settings = store.settings()
    try await bridge.send(command, settings: settings)
    if let state = try? await bridge.read(settings: settings) { try store.save(state: state) }
}
