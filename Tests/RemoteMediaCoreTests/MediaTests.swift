import XCTest
@testable import RemoteMediaCore

final class MediaTests: XCTestCase {
    private let reply = #"""
    array [
      dict entry( string "player" variant string "Symfonium" )
      dict entry( string "title" variant string "A \"quote\" \\ path" )
      dict entry( string "artist" variant string "Björk" )
      dict entry( string "album" variant string "" )
      dict entry( string "position" variant int32 12000 )
      dict entry( string "length" variant int32 248000 )
      dict entry( string "isPlaying" variant boolean true )
      dict entry( string "canSeek" variant boolean true )
      dict entry( string "playerList" variant array [ string "Symfonium" ] )
    ]
    """#

    func testParsesDBusEscapesUnicodeAndScalars() throws {
        let props = DBusParser.properties(reply)
        XCTAssertEqual(props["title"], "A \"quote\" \\ path")
        XCTAssertEqual(props["artist"], "Björk")
        XCTAssertEqual(props["album"], "")
        XCTAssertEqual(props["position"], "12000")
        XCTAssertNil(props["playerList"])
        let now = Date(timeIntervalSince1970: 100)
        let state = try MediaState(properties: props, now: now)
        XCTAssertEqual(state.duration, 248)
        XCTAssertEqual(state.elapsed(at: now.addingTimeInterval(5)), 17)
        XCTAssertEqual(state.elapsed(at: now.addingTimeInterval(999)), 248)
    }
    func testPausedAndUnavailableProgressDoesNotAdvance() throws {
        let now = Date()
        var props = DBusParser.properties(reply)
        props["isPlaying"] = "false"
        var state = try MediaState(properties: props, now: now)
        XCTAssertEqual(state.elapsed(at: now.addingTimeInterval(10)), 12)
        state.isPlaying = true
        state.available = false
        XCTAssertEqual(state.elapsed(at: now.addingTimeInterval(10)), 12)
    }
    func testRejectsMissingExpiredOrMalformedSession() {
        XCTAssertThrowsError(try MediaState(properties: [:]))
        var props = DBusParser.properties(reply)
        props["player"] = ""
        XCTAssertThrowsError(try MediaState(properties: props))
        props["player"] = "Symfonium"
        props["position"] = "nan"
        XCTAssertThrowsError(try MediaState(properties: props))
    }
    func testSharedSnapshotRoundTrip() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = SharedStore(directory: directory)
        var settings = ConnectionSettings()
        settings.deviceID = "test_device"
        try store.save(settings: settings)
        XCTAssertEqual(store.settings(), settings)
        let state = try MediaState(properties: DBusParser.properties(reply))
        try store.save(state: state)
        XCTAssertEqual(store.snapshot(), state)
    }
}
