import XCTest
@testable import RemoteMediaCore

private final class ResumeDBus: @unchecked Sendable {
    var reachable = true
    var paired = true
    var active = false
    var playing = false
    var confirmPlayback = true
    var malformed = false
    var pingCount = 0
    var actions: [String] = []

    func request(_ settings: ConnectionSettings, _ bus: String, _ path: String,
                 _ method: String, _ extras: [String]) throws -> String {
        if path.hasSuffix("/ping") {
            XCTAssertEqual(extras, ["string:" + KDEConnectBridge.resumeMessage])
            pingCount += 1
            if confirmPlayback { active = true; playing = true }
            return ""
        }
        if method.hasSuffix("sendAction") {
            actions += extras
            if confirmPlayback { playing = true }
            return ""
        }
        if extras == ["string:org.kde.kdeconnect.device"] {
            return """
            dict entry( string "isReachable" variant boolean \(reachable) )
            dict entry( string "isPaired" variant boolean \(paired) )
            """
        }
        if extras.last == "string:playerList" {
            return active ? "array [ string \"Symfonium\" ]" : "array [ ]"
        }
        if malformed { return "dict entry( string \"player\" variant string \"Symfonium\" )" }
        return """
        dict entry( string "player" variant string "\(active ? "Symfonium" : "")" )
        dict entry( string "title" variant string "Track" )
        dict entry( string "position" variant int32 12000 )
        dict entry( string "length" variant int32 240000 )
        dict entry( string "isPlaying" variant boolean \(playing) )
        dict entry( string "canSeek" variant boolean true )
        """
    }
}

final class ResumeTests: XCTestCase {
    private func settings() -> ConnectionSettings {
        var value = ConnectionSettings()
        value.deviceID = "r9"
        value.busAddress = "test-bus"
        value.resumeWithMacroDroid = true
        return value
    }

    func testExpiredSessionKeepsOnlyPlayAvailableAndFreezesCachedTrack() throws {
        let now = Date(timeIntervalSince1970: 100)
        let previous = try MediaState(properties: ["player": "Symfonium", "title": "Last track",
            "artist": "Artist", "localAlbumArtUrl": "file:///art.jpg", "position": "12000",
            "length": "240000", "isPlaying": "false", "canSeek": "true"], now: now)
        let state = MediaState(inactivePlayer: "Symfonium", previous: previous, canResume: true, now: now.addingTimeInterval(20))
        XCTAssertTrue(state.canPlay)
        XCTAssertFalse(state.available)
        XCTAssertFalse(state.isPlaying)
        XCTAssertFalse(state.canSeek)
        XCTAssertNil(state.volume)
        XCTAssertEqual(state.title, previous.title)
        XCTAssertEqual(state.artworkURL, previous.artworkURL)
        XCTAssertEqual(state.elapsed(at: now.addingTimeInterval(999)), 12)
        XCTAssertEqual(state.controlStatus, "Press Play to resume")
    }

    func testFallbackSendsOneNetworkPingAndWaitsForActualPlayback() async throws {
        let transport = ResumeDBus()
        let bridge = KDEConnectBridge(request: { try transport.request($0, $1, $2, $3, $4) })
        let inactive = try await bridge.read(settings: settings())
        XCTAssertTrue(inactive.canPlay)
        XCTAssertFalse(inactive.available)
        try await bridge.send(.play, settings: settings())
        XCTAssertEqual(transport.pingCount, 1)
        XCTAssertTrue(transport.actions.isEmpty)
        let playing = try await bridge.read(settings: settings())
        XCTAssertTrue(playing.available && playing.isPlaying)
    }

    func testNormalPausedSessionUsesMPRISPlayWithoutFallback() async throws {
        let transport = ResumeDBus()
        transport.active = true
        let bridge = KDEConnectBridge(request: { try transport.request($0, $1, $2, $3, $4) })
        try await bridge.send(.play, settings: settings())
        XCTAssertEqual(transport.pingCount, 0)
        XCTAssertEqual(transport.actions, ["string:Play"])
    }

    func testUnconfirmedResumeFailsWithoutRetryingPing() async throws {
        let transport = ResumeDBus()
        transport.confirmPlayback = false
        let bridge = KDEConnectBridge(request: { try transport.request($0, $1, $2, $3, $4) })
        do {
            try await bridge.send(.play, settings: settings())
            XCTFail("Sending a ping must not count as confirmed playback")
        } catch { XCTAssertTrue(error.localizedDescription.contains("not confirmed")) }
        XCTAssertEqual(transport.pingCount, 1)
    }

    func testDisconnectedUnpairedMalformedAndUnsupportedNeverSendFallback() async throws {
        for scenario in 0..<5 {
            let transport = ResumeDBus()
            var config = settings()
            switch scenario {
            case 0: transport.reachable = false
            case 1: transport.paired = false
            case 2: transport.malformed = true
            case 3: config.player = "Other player"
            default: config.resumeWithMacroDroid = false
            }
            let bridge = KDEConnectBridge(request: { try transport.request($0, $1, $2, $3, $4) })
            do { try await bridge.send(.play, settings: config); XCTFail("Unsafe fallback in scenario \(scenario)") }
            catch { }
            XCTAssertEqual(transport.pingCount, 0)
        }
    }

    func testInactiveSessionRejectsPauseNextPreviousAndSeek() async throws {
        let transport = ResumeDBus()
        let bridge = KDEConnectBridge(request: { try transport.request($0, $1, $2, $3, $4) })
        for command: MediaCommand in [.pause, .next, .previous, .volumeUp, .volumeDown] {
            do { try await bridge.send(command, settings: settings()); XCTFail("Command requires a live session") }
            catch { }
        }
        do { try await bridge.seek(to: 30, settings: settings()); XCTFail("Seek requires a live session") }
        catch { }
        XCTAssertEqual(transport.pingCount, 0)
        XCTAssertTrue(transport.actions.isEmpty)
    }

    func testLegacySettingsAndSnapshotsDecodeAndExpiredWidgetCannotResume() throws {
        let oldSettings = Data(#"{"deviceID":"r9","player":"Symfonium","dbusExecutable":"/bin/dbus-send","busAddress":""}"#.utf8)
        let config = try JSONDecoder().decode(ConnectionSettings.self, from: oldSettings)
        XCTAssertFalse(config.sessionResumeEnabled)
        var state = MediaState(inactivePlayer: "Symfonium", canResume: true)
        var object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(state)) as! [String: Any]
        for field in ["canResume", "isResuming", "statusMessage", "deviceID"] { object.removeValue(forKey: field) }
        let legacy = try JSONDecoder().decode(MediaState.self, from: JSONSerialization.data(withJSONObject: object))
        XCTAssertFalse(legacy.canPlay)
        let now = Date()
        let snapshot = WidgetSnapshot(state: state, publishedAt: now)
        XCTAssertTrue(snapshot.displayState(at: now).canPlay)
        XCTAssertFalse(snapshot.displayState(at: now.addingTimeInterval(301)).canPlay)
        XCTAssertEqual(snapshot.displayState(at: now.addingTimeInterval(301)).controlStatus, "Open from menu bar to reconnect")
        state.isResuming = true
        XCTAssertFalse(state.canPlay)
        XCTAssertEqual(state.controlStatus, "Resuming…")
        let pending = WidgetSnapshot(state: state, publishedAt: now)
        XCTAssertTrue(pending.needsReload(comparedTo: snapshot, at: now))
    }
    func testExportedMacroUsesExactNetworkMessageAndTargetedNativePlay() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let bytes = try Data(contentsOf: root.appendingPathComponent("inbox/remote-media-resume.macro"))
        let macro = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
        let trigger = try XCTUnwrap((macro["m_triggerList"] as? [[String: Any]])?.first)
        XCTAssertEqual(trigger["m_textContent"] as? String, KDEConnectBridge.resumeMessage)
        XCTAssertEqual(trigger["m_packageNameList"] as? [String], ["org.kde.kdeconnect_tp"])
        XCTAssertEqual(trigger["m_exactMatch"] as? Bool, true)
        XCTAssertEqual(trigger["m_supressMultiples"] as? Bool, false)
        let action = try XCTUnwrap((macro["m_actionList"] as? [[String: Any]])?.first)
        XCTAssertEqual(action["m_classType"] as? String, "ControlMediaAction")
        XCTAssertEqual(action["m_option"] as? String, "Play")
        XCTAssertEqual(action["m_packageName"] as? String, "app.symfonik.music.player")
        XCTAssertEqual(action["m_simulateMediaButton"] as? Bool, true)
    }

}
