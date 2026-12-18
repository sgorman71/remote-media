import AppKit
import XCTest
@testable import RemoteMedia

final class ApplicationIconTests: XCTestCase {
    private func fixture(iconName: String?, includeIcon: Bool = true) throws -> (Bundle, URL) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".bundle")
        let contents = root.appendingPathComponent("Contents")
        let resources = contents.appendingPathComponent("Resources")
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
        var info = ["CFBundleIdentifier": "com.sgorman71.icon-tests." + UUID().uuidString,
                    "CFBundlePackageType": "BNDL"]
        if let iconName { info["CFBundleIconFile"] = iconName }
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: contents.appendingPathComponent("Info.plist"))
        if includeIcon {
            let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
                .deletingLastPathComponent().deletingLastPathComponent()
            try FileManager.default.copyItem(at: repo.appendingPathComponent("packaging/remote-media.icns"),
                                            to: resources.appendingPathComponent("dock-icon.icns"))
        }
        return (try XCTUnwrap(Bundle(url: root)), root)
    }
    @MainActor func testLoadsDeclaredIconWithAndWithoutExtension() async throws {
        for name in ["dock-icon", "dock-icon.icns"] {
            let (bundle, root) = try fixture(iconName: name)
            defer { try? FileManager.default.removeItem(at: root) }
            let image = try XCTUnwrap(ApplicationIcon.image(in: bundle))
            XCTAssertTrue(image.isValid)
            XCTAssertTrue(image.representations.contains { $0.pixelsWide == 1024 })
        }
    }
    @MainActor func testMissingMetadataOrResourcePreservesExistingIcon() async throws {
        for name: String? in [nil, "missing-icon"] {
            let (bundle, root) = try fixture(iconName: name, includeIcon: false)
            defer { try? FileManager.default.removeItem(at: root) }
            let application = NSApplication.shared
            let existing = application.applicationIconImage
            XCTAssertNil(ApplicationIcon.image(in: bundle))
            XCTAssertFalse(ApplicationIcon.apply(from: bundle, to: application))
            XCTAssertTrue(application.applicationIconImage === existing)
        }
    }
}
