import XCTest
import RemoteMediaCore
@testable import RemoteMedia

private actor ResumeModelBridge: MediaBridge {
    var state: MediaState
    var pending: CheckedContinuation<Void, Error>?
    var started = false
    var startWaiter: CheckedContinuation<Void, Never>?
    var disconnected = false
    init(_ state: MediaState) { self.state = state }
    func discover(settings: ConnectionSettings) async throws -> [RemoteDevice] { [] }
    func read(settings: ConnectionSettings) async throws -> MediaState {
        if disconnected { throw BridgeError.unavailable("Device disconnected") }
        return state
    }
    func seek(to seconds: Double, settings: ConnectionSettings) async throws { }
    func send(_ command: MediaCommand, settings: ConnectionSettings) async throws {
        try await withCheckedThrowingContinuation { continuation in
            pending = continuation
            started = true
            startWaiter?.resume()
            startWaiter = nil
        }
    }
    func waitForSend() async {
        if !started { await withCheckedContinuation { startWaiter = $0 } }
    }
    func complete(_ fresh: MediaState?, error: String? = nil) {
        if let fresh { state = fresh }
        if let error { pending?.resume(throwing: BridgeError.unavailable(error)) }
        else { pending?.resume() }
        pending = nil
    }
    func update(_ fresh: MediaState) { state = fresh }
    func disconnect() { disconnected = true }
}

final class ResumeModelTests: XCTestCase {
    private func media() throws -> MediaState {
        try MediaState(properties: ["player": "Symfonium", "title": "Cached track",
            "artist": "Artist", "position": "12000", "length": "240000",
            "isPlaying": "false", "canSeek": "true"])
    }

    @MainActor func testAppResumePreservesTrackAndPublishesPendingUntilConfirmed() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = SharedStore(directory: directory)
        let paused = try media()
        let bridge = ResumeModelBridge(paused)
        let model = PlayerModel(bridge: bridge, store: store)
        await model.refresh()
        await bridge.update(MediaState(inactivePlayer: "Symfonium", canResume: true))
        await model.refresh()
        XCTAssertTrue(model.connected)
        XCTAssertEqual(model.status, "Press Play to resume")
        XCTAssertEqual(model.state?.title, paused.title)
        XCTAssertEqual(model.state?.canPlay, true)
        XCTAssertEqual(model.state?.canSeek, false)

        let task = Task { await model.send(.play) }
        await bridge.waitForSend()
        XCTAssertEqual(model.status, "Resuming…")
        XCTAssertEqual(store.widgetSnapshot()?.state.isResuming, true)
        var playing = paused
        playing.isPlaying = true
        await bridge.complete(playing)
        await task.value
        XCTAssertEqual(model.status, "Playing on Android")
        XCTAssertEqual(store.widgetSnapshot()?.state.isPlaying, true)
        XCTAssertNotEqual(model.state?.isResuming, true)
    }

    @MainActor func testWidgetResumeFailureKeepsReachableDeviceAndAllowsRetry() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = SharedStore(directory: directory)
        let bridge = ResumeModelBridge(MediaState(inactivePlayer: "Symfonium", canResume: true))
        let model = PlayerModel(bridge: bridge, store: store)
        await model.refresh()
        let queue = MediaCommandQueue(bridge: bridge, didStart: { command in
            await model.widgetCommandStarted(command)
        }, didFinish: { command, error in
            await model.widgetCommandFinished(command, error: error)
        })
        await queue.enqueue(.play, settings: model.settings)
        await bridge.waitForSend()
        XCTAssertEqual(store.widgetSnapshot()?.state.controlStatus, "Resuming…")
        await bridge.complete(nil, error: "Resume was not confirmed. Press Play to retry.")
        await queue.waitUntilIdle()
        XCTAssertTrue(model.connected)
        XCTAssertEqual(model.state?.canPlay, true)
        XCTAssertTrue(model.status.contains("not confirmed"))
        await model.refresh()
        XCTAssertTrue(model.status.contains("not confirmed"), "Polling must not erase the failure")
        await bridge.disconnect()
        await model.refresh()
        XCTAssertFalse(model.connected)
        XCTAssertEqual(store.widgetSnapshot()?.state.canPlay, false)
        XCTAssertEqual(model.status, "Device disconnected")
    }
    @MainActor func testLiveAppAndWidgetIntentResumeWhenRequested() async throws {
        guard ProcessInfo.processInfo.environment["REMOTE_MEDIA_LIVE_RESUME"] == "1" else {
            throw XCTSkip("Enable REMOTE_MEDIA_LIVE_RESUME for real KDE Connect app/intent resume tests.")
        }
        // Uses the existing paired network connection only. No ADB invocation exists here.
        let store = SharedStore()
        let original = store.settings()
        guard !original.deviceID.isEmpty, original.player == "Symfonium" else {
            throw XCTSkip("Requires saved settings for a paired Symfonium device and the resume macro.")
        }
        var configuration = original
        configuration.resumeWithMacroDroid = true
        try store.save(settings: configuration)
        defer { try? store.save(settings: original) }
        let model = HostServices.model
        model.settings = configuration
        await model.refresh()
        XCTAssertTrue(model.connected)
        if model.state?.isPlaying != true { await model.send(.play) }
        XCTAssertEqual(model.state?.isPlaying, true)

        for useWidget in [false, true] {
            await model.send(.pause)
            for _ in 0..<25 {
                try await Task.sleep(for: .seconds(1))
                await model.refresh()
                if model.state?.available == false { break }
            }
            XCTAssertTrue(model.connected, "An expired session must not look disconnected")
            XCTAssertEqual(model.state?.available, false)
            XCTAssertEqual(model.status, "Press Play to resume")
            let title = model.state?.title
            if useWidget {
                let before = await HostServices.widgetCommands.statistics()
                _ = try await PlayRemoteMediaIntent().perform()
                await HostServices.widgetCommands.waitUntilIdle()
                let after = await HostServices.widgetCommands.statistics()
                XCTAssertEqual(after.completed, before.completed + 1)
                XCTAssertEqual(after.failed, before.failed)
            } else { await model.send(.play) }
            XCTAssertEqual(model.state?.isPlaying, true)
            XCTAssertEqual(model.state?.available, true)
            XCTAssertEqual(model.state?.title, title)
            XCTAssertNil(HostServices.playerWindow.window, "Playback intents must not open the player")
            XCTAssertEqual(store.widgetSnapshot()?.state.isPlaying, true)
        }
        await model.send(.pause)
    }

}
