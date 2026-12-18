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
}
