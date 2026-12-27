import XCTest
@testable import RemoteMediaCore

final class WidgetTests: XCTestCase {
    private func state(at date: Date = Date(timeIntervalSince1970: 100)) throws -> MediaState {
        try MediaState(properties: ["player": "Symfonium", "title": "Track", "position": "10000",
            "length": "240000", "isPlaying": "true", "canSeek": "true"], now: date)
    }
    func testExpiredSnapshotDisablesControlsAndFreezesProgress() throws {
        let now = Date(timeIntervalSince1970: 100)
        let snapshot = WidgetSnapshot(state: try state(at: now), publishedAt: now)
        XCTAssertTrue(snapshot.displayState(at: now.addingTimeInterval(10)).available)
        let expired = snapshot.displayState(at: now.addingTimeInterval(301))
        XCTAssertFalse(expired.available)
        XCTAssertEqual(expired.elapsed(at: now.addingTimeInterval(999)), 240)
    }
    func testMeaningfulChangesReloadButNormalProgressDoesNot() throws {
        let now = Date(timeIntervalSince1970: 100)
        let old = WidgetSnapshot(state: try state(at: now), publishedAt: now)
        var fresh = old
        fresh.state.sampledAt = now.addingTimeInterval(1)
        fresh.state.position = 11
        fresh.publishedAt = now.addingTimeInterval(1)
        XCTAssertFalse(fresh.needsReload(comparedTo: old, at: fresh.publishedAt))
        fresh.state.position = 50
        XCTAssertTrue(fresh.needsReload(comparedTo: old, at: fresh.publishedAt))
        fresh = old
        fresh.state.isPlaying = false
        XCTAssertTrue(fresh.needsReload(comparedTo: old, at: now))
        XCTAssertTrue(old.needsReload(comparedTo: old, at: now.addingTimeInterval(120)))
    }
    func testSharedArtworkCopiedAndTraversalRejected() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let source = directory.appendingPathComponent("source.jpg")
        let bytes = Data([0xff, 0xd8, 0xff, 0xd9])
        try bytes.write(to: source)
        let store = SharedStore(directory: directory.appendingPathComponent("shared"))
        var media = try state()
        media.artworkURL = source.absoluteString
        let payload = try store.publishWidget(state: media)
        let name = try XCTUnwrap(payload.artworkFile)
        let copy = try XCTUnwrap(store.artworkURL(named: name))
        XCTAssertEqual(try Data(contentsOf: copy), bytes)
        XCTAssertNil(store.artworkURL(named: "../source.jpg"))
        XCTAssertEqual(store.widgetSnapshot(), payload)
        try FileManager.default.removeItem(at: source)
        XCTAssertEqual(try store.publishWidget(state: media).artworkFile, name)
    }
    func testMissingArtworkPublishesUsableMetadata() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = SharedStore(directory: directory)
        var media = try state()
        media.artworkURL = "https://example.invalid/artwork.jpg"
        let payload = try store.publishWidget(state: media)
        XCTAssertNil(payload.artworkFile)
        XCTAssertEqual(payload.state.title, "Track")
    }

    func testTrackReloadWaitsBrieflyForArtworkAndReloadsWhenReady() throws {
        let now = Date(timeIntervalSince1970: 100)
        let old = WidgetSnapshot(state: try state(at: now), artworkFile: "old", publishedAt: now)
        var policy = WidgetReloadPolicy()
        XCTAssertTrue(policy.shouldReload(old, at: now))
        var next = old
        next.state.title = "Next track"
        XCTAssertFalse(policy.shouldReload(next, at: now.addingTimeInterval(1)))
        XCTAssertFalse(policy.shouldReload(next, at: now.addingTimeInterval(1.5)))
        next.artworkFile = "new"
        XCTAssertTrue(policy.shouldReload(next, at: now.addingTimeInterval(1.6)))
    }
    func testArtworkWaitIsBoundedAndLateArtworkStillReloads() throws {
        let now = Date(timeIntervalSince1970: 100)
        let old = WidgetSnapshot(state: try state(at: now), artworkFile: "old", publishedAt: now)
        var policy = WidgetReloadPolicy()
        _ = policy.shouldReload(old, at: now)
        var next = old
        next.state.title = "Next track"
        next.artworkFile = nil
        XCTAssertFalse(policy.shouldReload(next, at: now.addingTimeInterval(1)))
        XCTAssertTrue(policy.shouldReload(next, at: now.addingTimeInterval(1.9)))
        next.artworkFile = "late"
        XCTAssertTrue(policy.shouldReload(next, at: now.addingTimeInterval(2)))
    }
    func testNativeVolumeSendsOnePingPerPressEvenAtZeroPercent() async throws {
        let stub = VolumeStub()
        stub.reported = 0
        let bridge = KDEConnectBridge(request: { try stub.request($0, $1, $2, $3, $4) }, sleep: { _ in })
        var config = ConnectionSettings()
        config.deviceID = "test"
        config.busAddress = "mock"
        config.macroVolumeDeviceID = config.deviceID
        let state = try await bridge.read(settings: config)
        XCTAssertTrue(state.canAdjustVolume(.volumeDown))
        for direction in [MediaCommand.volumeDown, .volumeDown, .volumeUp] {
            try await bridge.send(direction, settings: config)
        }
        XCTAssertEqual(stub.pings, ["down", "down", "up"].map { "string:remote-media:volume:\($0):v1" })
        XCTAssertTrue(stub.writes.isEmpty)
        config.deviceID = "other"
        let other = try await bridge.read(settings: config)
        XCTAssertFalse(other.canAdjustVolume(.volumeDown))
        XCTAssertTrue(other.canAdjustVolume(.volumeUp))
    }

    func testR9VolumeAcknowledgesRoundedReplyWithoutRetry() async throws {
        let stub = VolumeStub()
        let bridge = KDEConnectBridge(request: { try stub.request($0, $1, $2, $3, $4) }, sleep: { _ in })
        var config = ConnectionSettings()
        config.deviceID = "test"
        config.busAddress = "mock"
        try await bridge.send(.volumeUp, settings: config)
        XCTAssertEqual(stub.writes, [7])
        XCTAssertEqual(stub.reported, 6)
        try await bridge.send(.volumeDown, settings: config)
        XCTAssertEqual(stub.writes, [7, 5])
        XCTAssertEqual(stub.reported, 5)
    }

    func testUnchangedReplyStillTimesOutWithoutResending() async throws {
        let stub = VolumeStub()
        stub.respond = false
        let bridge = KDEConnectBridge(request: { try stub.request($0, $1, $2, $3, $4) }, sleep: { _ in })
        var config = ConnectionSettings()
        config.deviceID = "test"
        config.busAddress = "mock"
        do {
            try await bridge.send(.volumeUp, settings: config)
            XCTFail("Expected a timeout")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("acknowledgement timed out"))
        }
        XCTAssertEqual(stub.writes, [7])
    }

    func testVolumePlanIsDeviceSpecific() {
        let other = VolumeStep.plan(current: 5, command: .volumeUp, deviceName: "Another device")
        XCTAssertEqual(other?.request, 6)
        XCTAssertEqual(other?.expected, 6)
        let down = VolumeStep.plan(current: 5, command: .volumeDown, deviceName: "FiiO R9")
        XCTAssertEqual(down?.request, 4)
        XCTAssertEqual(down?.expected, 4)
    }

    func testSingleVolumeStepsAndBounds() throws {
        XCTAssertEqual(VolumeStep.target(current: 16, command: .volumeDown), 15)
        XCTAssertEqual(VolumeStep.target(current: 15, command: .volumeUp), 16)
        XCTAssertEqual(VolumeStep.target(current: 0, command: .volumeDown), 0)
        XCTAssertEqual(VolumeStep.target(current: 100, command: .volumeUp), 100)
        var props = ["player": "Symfonium", "position": "0", "length": "1000", "isPlaying": "true", "volume": "16"]
        XCTAssertEqual(try MediaState(properties: props).volume, 16)
        props["volume"] = "101"
        XCTAssertNil(try MediaState(properties: props).volume)
    }
    func testOldSnapshotWithoutVolumeStillDecodes() throws {
        let original = try state()
        var object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(original)) as! [String: Any]
        object.removeValue(forKey: "volume")
        let decoded = try JSONDecoder().decode(MediaState.self, from: JSONSerialization.data(withJSONObject: object))
        XCTAssertNil(decoded.volume)
        XCTAssertEqual(decoded.title, original.title)
    }
    func testLiveR9VolumeWhenRequested() async throws {
        guard ProcessInfo.processInfo.environment["REMOTE_MEDIA_LIVE_VOLUME"] == "1" else {
            throw XCTSkip("Set REMOTE_MEDIA_LIVE_VOLUME=1 for the paired R9 one-step volume smoke test.")
        }
        let bridge = KDEConnectBridge()
        var config = ConnectionSettings()
        let devices = try await bridge.discover(settings: config)
        guard devices.count == 1, devices.first?.name == "FiiO R9" else {
            throw XCTSkip("Requires one paired, reachable FiiO R9.")
        }
        config.deviceID = try XCTUnwrap(devices.first?.id)
        let before = try await bridge.read(settings: config)
        let volume = try XCTUnwrap(before.volume)
        guard let down = VolumeStep.plan(current: volume, command: .volumeDown, deviceName: before.deviceName),
              VolumeStep.plan(current: down.expected, command: .volumeUp, deviceName: before.deviceName)?.expected == volume else {
            throw XCTSkip("Cannot restore the reported starting volume.")
        }
        try await bridge.send(.volumeDown, settings: config)
        let changed = try await bridge.read(settings: config)
        guard changed.volume == down.expected else { return XCTFail("Unexpected level, stopping") }
        try await bridge.send(.volumeUp, settings: config)
        let restored = try await bridge.read(settings: config)
        XCTAssertEqual(restored.volume, volume)
    }
}

// Each stub is used serially by one bridge, with reads after awaited sends.
private final class VolumeStub: @unchecked Sendable {
    var pings: [String] = []
    var writes: [Int] = []
    var reported = 5
    var respond = true

    func request(_ settings: ConnectionSettings, _ bus: String, _ path: String,
                 _ method: String, _ extras: [String]) throws -> String {
        if method == "org.kde.kdeconnect.device.ping.sendPing" {
            XCTAssertEqual(path, "/modules/kdeconnect/devices/test/ping")
            pings.append(contentsOf: extras)
            return ""
        }
        if method.hasSuffix(".Set") {
            XCTAssertEqual(extras.dropLast().last, "string:volume")
            let value = try XCTUnwrap(extras.last.flatMap { Int($0.split(separator: ":").last ?? "") })
            writes.append(value)
            if respond {
                let index = (Double(value) * 1.2).rounded()
                reported = Int(index * 100 / 120)
            }
            return ""
        }
        if extras == ["string:org.kde.kdeconnect.device"] {
            return """
            dict entry( string "name" variant string "FiiO R9" )
            dict entry( string "isReachable" variant boolean true )
            dict entry( string "isPaired" variant boolean true )
            """
        }
        return """
        dict entry( string "player" variant string "Symfonium" )
        dict entry( string "position" variant int32 1000 )
        dict entry( string "length" variant int32 50000 )
        dict entry( string "isPlaying" variant boolean true )
        dict entry( string "volume" variant int32 \(reported) )
        """
    }
}
