import AppKit
import SwiftUI

/// The menu-bar action is the only caller. Host/intent launches create no windows.
@MainActor
final class PlayerWindowController {
    private let model: PlayerModel
    private(set) var window: NSWindow?

    init(model: PlayerModel) { self.model = model }

    func openFromMenu() {
        if window == nil {
            let content = NSHostingController(rootView: PlayerView(model: model))
            content.sizingOptions = [.preferredContentSize, .minSize, .maxSize]
            let player = NSWindow(contentViewController: content)
            player.styleMask = [.titled, .closable, .miniaturizable]
            player.title = "Remote Media"
            player.identifier = NSUserInterfaceItemIdentifier("player")
            player.isRestorable = false
            player.isReleasedWhenClosed = false
            // SwiftUI's preferred size may be zero before its first layout pass.
            player.setContentSize(NSSize(width: 390, height: 530))
            player.center()
            window = player
        }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
