import XCTest
@testable import RemoteMediaCore

private actor DelayedBridge: MediaBridge {
    private var commands: [MediaCommand] = []
    private var devices: [String] = []
    private var active = 0
    private var maximumActive = 0
    func discover(settings: ConnectionSettings) async throws -> [RemoteDevice] { [] }
    func read(settings: ConnectionSettings) async throws -> MediaState { throw BridgeError.unavailable("Not used") }
    func seek(to seconds: Double, settings: ConnectionSettings) async throws {}
    func send(_ command: MediaCommand, settings: ConnectionSettings) async throws {
        active += 1
        maximumActive = max(maximumActive, active)
        defer { active -= 1 }
        try await Task.sleep(for: .milliseconds(25))
        commands.append(command)
        devices.append(settings.deviceID)
        if command == .next { throw BridgeError.unavailable("Simulated failure") }
    }
    func results() -> ([MediaCommand], [String], Int) { (commands, devices, maximumActive) }
}

final class CommandQueueTests: XCTestCase {
    func testRapidBurstPreservesEveryPressInOrderWithoutOverlap() async throws {
        let bridge = DelayedBridge()
        let queue = MediaCommandQueue(bridge: bridge)
        let commands: [MediaCommand] = [.volumeUp, .volumeUp, .volumeDown, .volumeUp, .pause]
        for command in commands { await queue.enqueue(command, settings: ConnectionSettings()) }
        // All presses are accepted while the first slow command is in flight.
        let accepted = await queue.statistics()
        XCTAssertEqual(accepted.received, commands.count)
        XCTAssertLessThan(accepted.completed, commands.count)
        await queue.waitUntilIdle()
        let (actual, _, maxActive) = await bridge.results()
        let totals = await queue.statistics()
        XCTAssertEqual(actual, commands)
        XCTAssertEqual(maxActive, 1)
        XCTAssertEqual(totals.completed, commands.count)
        XCTAssertEqual(totals.failed, 0)
    }
    func testFailureIsCountedWithoutRetryOrLosingFollowingPress() async throws {
        let bridge = DelayedBridge()
        let queue = MediaCommandQueue(bridge: bridge)
        var settings = ConnectionSettings()
        settings.deviceID = "first"
        await queue.enqueue(.next, settings: settings)
        settings.deviceID = "second"
        await queue.enqueue(.pause, settings: settings)
        await queue.waitUntilIdle()
        let (commands, devices, _) = await bridge.results()
        let totals = await queue.statistics()
        XCTAssertEqual(commands, [.next, .pause])
        XCTAssertEqual(devices, ["first", "second"])
        XCTAssertEqual(totals.received, 2)
        XCTAssertEqual(totals.completed, 1)
        XCTAssertEqual(totals.failed, 1)
        await queue.enqueue(.play, settings: settings)
        await queue.waitUntilIdle()
        let final = await queue.statistics()
        XCTAssertEqual(final.completed, 2)
    }
    func testLiveR9TwoPressBurstWhenRequested() async throws {
        guard ProcessInfo.processInfo.environment["REMOTE_MEDIA_LIVE_VOLUME"] == "1" else {
            throw XCTSkip("Enable REMOTE_MEDIA_LIVE_VOLUME for the R9 two-press queue test.")
        }
        let bridge = KDEConnectBridge()
        var config = ConnectionSettings()
        let devices = try await bridge.discover(settings: config)
        guard devices.count == 1, devices.first?.name == "FiiO R9" else { throw XCTSkip("Requires one paired, reachable FiiO R9.") }
        config.deviceID = try XCTUnwrap(devices.first?.id)
        let before = try await bridge.read(settings: config)
        guard before.available, before.nativeVolume == true else { throw XCTSkip("Requires active R9 playback.") }
        let volume = try hardwareVolume()
        guard volume >= 2 else { throw XCTSkip("Too close to minimum") }
        let queue = MediaCommandQueue(bridge: bridge)
        await queue.enqueue(.volumeDown, settings: config)
        await queue.enqueue(.volumeDown, settings: config)
        await queue.waitUntilIdle()
        try await Task.sleep(nanoseconds: 500_000_000)
        let changed = try hardwareVolume()
        let burst = await queue.statistics()
        guard changed == volume - 2, burst.failed == 0 else { return XCTFail("Unexpected burst result, stopping") }
        await queue.enqueue(.volumeUp, settings: config)
        await queue.enqueue(.volumeUp, settings: config)
        await queue.waitUntilIdle()
        try await Task.sleep(nanoseconds: 500_000_000)
        let restored = try hardwareVolume()
        let totals = await queue.statistics()
        XCTAssertEqual(burst.received, 2)
        XCTAssertEqual(burst.completed, 2)
        XCTAssertEqual(burst.failed, 0)
        XCTAssertEqual(restored, volume)
        XCTAssertEqual(totals.completed, 4)
        XCTAssertEqual(totals.failed, 0)
    }
}
