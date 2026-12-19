import AppKit
import XCTest
import RemoteMediaCore
@testable import RemoteMedia

final class WindowActivationTests: XCTestCase {
    @MainActor func testReopenDoesNotRequestDefaultWindowPresentation() {
        let delegate = RemoteMediaDelegate()
        for hasVisibleWindows in [false, true] {
            XCTAssertFalse(delegate.applicationShouldHandleReopen(
                NSApplication.shared, hasVisibleWindows: hasVisibleWindows))
        }
        XCTAssertFalse(delegate.applicationShouldTerminateAfterLastWindowClosed(NSApplication.shared))
    }

    func testWidgetCommandsDoNotRequestForegroundLaunch() {
        XCTAssertFalse(IgnoreWidgetTapIntent.openAppWhenRun)
        XCTAssertFalse(PlayRemoteMediaIntent.openAppWhenRun)
        XCTAssertFalse(PauseRemoteMediaIntent.openAppWhenRun)
        XCTAssertFalse(NextRemoteMediaIntent.openAppWhenRun)
        XCTAssertFalse(PreviousRemoteMediaIntent.openAppWhenRun)
        XCTAssertFalse(VolumeDownRemoteMediaIntent.openAppWhenRun)
        XCTAssertFalse(VolumeUpRemoteMediaIntent.openAppWhenRun)
    }
    @MainActor func testOnlyExplicitMenuOpenCreatesOneReusableWindow() throws {
        _ = NSApplication.shared
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = PlayerModel(store: SharedStore(directory: directory))
        let controller = PlayerWindowController(model: model)
        XCTAssertNil(controller.window, "Starting the menu-bar host must not create a player")
        controller.openFromMenu()
        let first = try XCTUnwrap(controller.window)
        defer { first.close() }
        XCTAssertTrue(first.isVisible)
        XCTAssertEqual(first.contentLayoutRect.width, 390, accuracy: 1)
        XCTAssertGreaterThan(first.contentLayoutRect.height, 400)
        XCTAssertFalse(first.isRestorable, "A background relaunch must not restore this window")
        for _ in 0..<3 {
            controller.openFromMenu()
            XCTAssertTrue(controller.window === first)
        }
        first.close()
        XCTAssertFalse(first.isVisible)
        controller.openFromMenu()
        XCTAssertTrue(controller.window === first)
        XCTAssertTrue(first.isVisible)
    }

    @MainActor func testBackgroundWidgetTapDoesNotCreateOrOpenAPlayer() async throws {
        let controller = HostServices.playerWindow
        XCTAssertNil(controller.window)
        _ = try await IgnoreWidgetTapIntent().perform()
        XCTAssertNil(controller.window)
    }

}
