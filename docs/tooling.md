# Implementation tools

| Tool | Role | Verified version |
|---|---|---|
| Xcode | Apple SDKs, Swift compiler and development | 27.3 (27C47) |
| Swift / Swift Package Manager | Compile app/core, run tests; Swift 5 language mode | 6.4.4 |
| SwiftUI / AppKit | Native mini-player and floating window | Installed macOS SDK |
| Foundation / Combine | Models, persistence, process calls, UI state | Installed macOS SDK |
| App Intents | Host-routed widget command entry points | Installed macOS SDK |
| KDE Connect Mac | Existing paired network bridge and artwork cache | 26.08.2 |
| KDE Connect Android | Android MediaSession access | 1.37.6 (F-Droid) |
| D-Bus dbus-send | Local daemon inspection and control | 1.16.6 |
| Android Platform Tools / ADB | Device diagnostics and installation only | 37.0.3 |
| WidgetKit | Medium/large desktop widget, timeline and date-based progress | Installed macOS SDK |
| codesign / Xcode signing | Apple Development signing of host and sandboxed extension | Team 7STVD262V9 |
| Python 3 | Reproduce committed Xcode project; no external modules | System/local installation |
| Git | Local source control | System installation |

No external Swift packages. Existing tools were installed during the authorized initial POC. Reproduce those specific versions when diagnosing the current setup; do not silently upgrade tools during app builds.

Use `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`; the global selected developer directory remains unchanged.

Upstream references:

- https://github.com/KDE/kdeconnect-meta/blob/work/protocol-schemas/protocol.md
- https://github.com/KDE/kdeconnect-android
- https://docs.symfonium.app/wiki/other/symfonium-api-allow-control-from-other-apps-like-tasker/
- https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date/
- https://developer.apple.com/documentation/widgetkit/adding-interactivity-to-widgets-and-live-activities/

## Xcode target configuration

`RemoteMedia.xcodeproj` uses a local Swift package reference for RemoteMediaCore. `scripts/generate-xcode-project.py` reproducibly generates the host and extension targets and shared scheme. Both use arm64, macOS 14 deployment target, Swift 5 language mode and the installed Apple Development certificate. `scripts/build-app.sh` invokes a signed Release Xcode build at `.build-output/xcode/Build/Products/Release/Remote Media.app`.

The certificate display-name suffix is not its team identifier: the verified certificate OU is `7STVD262V9`. macOS team-prefixed App Groups do not require an iOS provisioning profile. No private keys or credentials are stored in the repository.

Xcode emits existing CoreDevice/CoreSimulator compatibility diagnostics on this machine. These did not prevent the successful native macOS Debug build; simulator targets are outside scope.

Icon generation: `scripts/generate-icon.swift` uses AppKit vector drawing; `scripts/generate-icon.sh` builds exact 16–1024 pixel PNG representations and calls macOS iconutil. The resulting original ICNS resource is embedded by Xcode. No image-generation service or new package is required.

Widget command diagnostics use the built-in OSLog Logger with subsystem `com.sgorman71.remote-media` and category `WidgetCommands`. Logs contain command names and per-process IDs/counts; connection details and track metadata are not logged. No extra logging tool or package is installed.

App-only icon regression tests live in `RemoteMediaAppTests` and run with `swift test`. They validate declared ICNS names with/without extensions and preservation of the existing icon when metadata/resources are unavailable. They use temporary bundles and do not reset global icon caches.

The menu-bar host uses SwiftUI MenuBarExtra with LSUIElement. NSRunningApplication activation policy 1 confirms the installed host is an accessory without a Dock tile. The app icon remains a Finder/bundle resource.

## Replacing an installed development build

A running WidgetKit extension can retain the previous binary after its app bundle is replaced. For a local upgrade, stop only Remote Media's host and widget-extension processes, copy the signed full app bundle to /Applications, and launch that installed copy. Match the executable path from `ps -axo pid,comm`; an anchored `pgrep -f` pattern can miss a process with extra launch arguments. Do not restart KDE Connect or unrelated widget processes.

Use `pluginkit -m -A -D -v -i com.sgorman71.remote-media.widget` to inspect duplicate registrations. During this fix, four development registrations were removed with `pluginkit -r` using their exact extension paths, preserving every development file. The installed extension was added with `pluginkit -a '/Applications/Remote Media.app/Contents/PlugIns/RemoteMediaWidget.appex'` and selected with `pluginkit -e use -i com.sgorman71.remote-media.widget`. One selected installed 0.5.1 registration remained. Xcode may register a development copy again on a future build; this cleanup is an installation step, not automatic runtime behavior.

Fresh-timeline delivery was verified in the RemoteMediaWidget process logs: the new installed process reported a successful systemMedium timeline request. A reload API request alone does not establish that a visible widget has updated.
