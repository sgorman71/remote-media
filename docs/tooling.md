# Implementation tools

| Tool | Role | Verified version |
|---|---|---|
| Xcode | Apple SDKs, Swift compiler and development | 27.3 (27C47) |
| Swift / Swift Package Manager | Compile app/core, run tests; Swift 5 language mode | 6.4.4 |
| SwiftUI / AppKit | Native mini-player and floating window | Installed macOS SDK |
| Foundation / Combine | Models, persistence, process calls, UI state | Installed macOS SDK |
| App Intents | Future widget command entry points | Installed macOS SDK |
| KDE Connect Mac | Existing paired network bridge and artwork cache | 26.08.2 |
| KDE Connect Android | Android MediaSession access | 1.37.6 (F-Droid) |
| D-Bus dbus-send | Local daemon inspection and control | 1.16.6 |
| Android Platform Tools / ADB | Device diagnostics and installation only | 37.0.3 |
| codesign | Ad-hoc development bundle signing | System tool |
| Git | Local source control | System installation |

No external Swift packages. Existing tools were installed during the authorized initial POC. Reproduce those specific versions when diagnosing the current setup; do not silently upgrade tools during app builds.

Use `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`; the global selected developer directory remains unchanged.

Upstream references:

- https://github.com/KDE/kdeconnect-meta/blob/work/protocol-schemas/protocol.md
- https://github.com/KDE/kdeconnect-android
- https://docs.symfonium.app/wiki/other/symfonium-api-allow-control-from-other-apps-like-tasker/
- https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date/
- https://developer.apple.com/documentation/widgetkit/adding-interactivity-to-widgets-and-live-activities/
