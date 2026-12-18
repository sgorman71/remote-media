import AppKit
import XCTest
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
        XCTAssertFalse(PlayRemoteMediaIntent.openAppWhenRun)
        XCTAssertFalse(PauseRemoteMediaIntent.openAppWhenRun)
        XCTAssertFalse(NextRemoteMediaIntent.openAppWhenRun)
        XCTAssertFalse(PreviousRemoteMediaIntent.openAppWhenRun)
        XCTAssertFalse(VolumeDownRemoteMediaIntent.openAppWhenRun)
        XCTAssertFalse(VolumeUpRemoteMediaIntent.openAppWhenRun)
    }
}
