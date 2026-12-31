# Remote Media

Version **1.0.0** (build **11**) · [Changelog](CHANGELOG.md)

Control music playing on an Android device from a native macOS mini-player and desktop widget. **Audio stays on Android**; the Mac displays artwork and playback information and sends remote commands.

<p align="center">
  <a href="https://github.com/sgorman71/remote-media/actions/workflows/validate.yml"><img alt="Swift checks status" src="https://img.shields.io/github/actions/workflow/status/sgorman71/remote-media/validate.yml?branch=main&amp;label=Swift%20checks"></a>
  <a href="#dependencies"><img alt="target macOS 14+ arm64" src="https://img.shields.io/badge/target-macOS%2014%2B%20arm64-007ec6"></a>
  <a href="LICENSE.md"><img alt="license Personal Use" src="https://img.shields.io/badge/license-Personal%20Use-5555aa"></a>
</p>

The app runs in the **menu bar**, with no Dock icon. Close the player window to keep controls available through the widget. Use the menu-bar speaker icon → **Open Player** to reopen it, or **Quit Remote Media** to stop the host.

![Remote Media desktop widget with artwork, playback progress and controls](docs/screenshots/desktop-widget.png)

## Intended use and compatibility

Built initially for an Apple Silicon Mac controlling **Symfonium on a FiiO R9 running Android 12**. Device and player selection are configurable, and the shared core is designed to accommodate more Android players later. Other hardware/player combinations are not yet validated.

This is a local development prototype, not a standalone audio player or a replacement Android app. It uses Android's MediaSession through KDE Connect. It does not require Symfonium's private data, root access, screen mirroring, or audio forwarding.

## Features

- Artwork, track title, artist, album, elapsed time and duration.
- Previous, play/pause and next from the app and widget.
- Seeking and optional always-on-top in the mini-player.
- Widget volume on a device named `FiiO R9` always uses native MacroDroid steps. Other device names use KDE Connect percentage controls.
- Medium and large widgets with a charcoal gradient, tall artwork and date-based progress.
- Host command queue for rapid delivered presses, with receipt/completion/failure diagnostics.
- Menu-bar access while the player window is closed.

<img src="docs/screenshots/mini-player.png" alt="Remote Media mini-player showing album artwork, a seek slider and transport controls" width="390">

Screenshots supplied by the project owner show the mini-player and desktop widget; displayed music artwork belongs to its respective owners.

## Dependencies

| Dependency | Where | Purpose |
|---|---|---|
| KDE Connect | Mac **and** Android | Paired, encrypted local-network transport; exposes Android media metadata, artwork and controls |
| D-Bus (`dbus-send`) | Mac | Communicates with the already running KDE Connect daemon |
| Android media player with MediaSession support | Android | Publishes now-playing information and accepts controls; Symfonium is the tested player |
| Full Xcode and Apple Development signing identity | Build machine | Builds/signs the native app and sandboxed WidgetKit extension |
| Swift / Swift Package Manager | Included with Xcode | Compiles the shared core/app and runs tests; no external Swift packages |
| Python 3 | Build tooling | Regenerates the committed Xcode project; standard library only |
| AppKit, SwiftUI, WidgetKit, App Intents, Foundation, Combine, CryptoKit | macOS SDK | Native UI, desktop widget, host-routed commands, state and artwork storage |

**ADB is optional and used only for development diagnostics and hardware tests. The app does not use ADB at runtime.** Homebrew is a convenient installer, not an app runtime dependency. Icon generation uses the macOS `iconutil` tool and AppKit.

Current validated tools: Xcode 27.3 / Swift 6.4.4, KDE Connect Mac 26.08.2, KDE Connect Android 1.37.6, and D-Bus 1.16.6. Deployment target is macOS 14, but this repository currently builds **arm64 only**, and testing covers the development Mac rather than every macOS 14+ system. See [tooling](docs/tooling.md).

## Set up KDE Connect first

1. Install KDE Connect on the Mac and Android device from the [official download page](https://kdeconnect.kde.org/download.html). Pair the devices over a reachable local network. The tested R9 uses Ethernet; Wi-Fi is also supported by KDE Connect.
2. On Android, enable KDE Connect's **Media Player Control** plugin and grant notification-listener access so it can discover media sessions. Remote Media does not need contacts, SMS, microphone or camera access.
3. Install D-Bus on the Mac. For Homebrew installations:

   ```sh
   brew install --cask kde-connect
   brew install dbus
   ```

4. Start the paired Mac KDE Connect instance. Avoid launching duplicate daemons. Remote Media does not start, stop, install or pair KDE Connect for you.
5. Start playback in Symfonium on the R9.

## Optional KDE Connect recovery

After a switch reboot, KDE Connect can stay running while the FiiO R9 remains disconnected. The [standalone macOS watchdog](docs/kde-connect-watchdog.md) checks every 30 seconds, requests rediscovery, and can restart KDE Connect if the R9 stays online but disconnected. Install it separately only if you want automatic restarts, which may interrupt other KDE Connect sessions.

## Build and run

There is no downloadable signed release yet. Build from source with full Xcode:

```sh
git clone https://github.com/sgorman71/remote-media.git
cd remote-media
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test
swift build
```

The committed signing setup belongs to the development machine. **To build under another Apple Developer team**, update these together:

- `scripts/generate-xcode-project.py`: `DEVELOPMENT_TEAM` and bundle identifiers as appropriate.
- `packaging/app.entitlements` and `packaging/widget.entitlements`: use your team-prefixed App Group identifier.
- `packaging/info.plist` and `packaging/widget-info.plist`: match `RemoteMediaAppGroup` to that identifier.

Then regenerate and build:

```sh
python3 scripts/generate-xcode-project.py
./scripts/build-app.sh
open '.build-output/xcode/Build/Products/Release/Remote Media.app'
```

Or open `RemoteMedia.xcodeproj` in Xcode, choose **RemoteMedia → My Mac**, and build. The Xcode build embeds the widget extension; the SwiftPM executable alone does not package a widget. No third-party project generator is needed. Do not commit signing credentials, private keys or provisioning profiles.

For regular use, install the **complete app bundle** in `/Applications` and launch that copy. The host is unsandboxed for local D-Bus access; the widget is sandboxed. This is a development build, not a notarized App Store distribution.

## Connect and use the widget

1. Launch Remote Media from Applications to start its menu-bar host. Choose **Open Player** from the menu-bar speaker icon when you want the player window.
2. In Connection settings, select the paired Android device and enter the KDE Connect player name, normally `Symfonium`. A sole reachable paired device is selected automatically.
3. The default `dbus-send` path is `/opt/homebrew/bin/dbus-send`. Change it for another Homebrew prefix or installation. Leave the D-Bus address blank for automatic socket discovery.
4. Confirm artwork and playback details appear in the mini-player.
5. Right-click the desktop → **Edit Widgets** → **Remote Media**, then add the medium or large widget.

**Keep both Remote Media and the paired KDE Connect instance running.** Remote Media stays in the menu bar when its player window closes. Quitting it stops updates and commands. It does not install a login item or auto-start service.

### Single-step volume on the R9

Enable KDE Connect Ping and notifications, and give MacroDroid notification access as described in [resume setup](docs/session-resume.md). Import [Volume Down](inbox/remote-media-volume-down.macro) and [Volume Up](inbox/remote-media-volume-up.macro) once each. Check that both are enabled. Keep the KDE Connect device name `FiiO R9`. The widget selects the macros automatically. Resume is independent.

Each press sends one KDE Connect notification for a native volume action. Android chooses the active stream and enforces its limits. Check that the R9 adjusts media volume when playing. Keep notifications enabled. The app cannot confirm delivery or hardware volume, and never retries a relative step. Neither ADB nor USB is needed.

### Widget controls

The widget's center control plays/pauses; adjacent controls select previous/next; outer speaker controls change volume. The widget progress bar is read-only—seek in the mini-player. For expired Symfonium sessions, enable the optional [resume bridge](docs/session-resume.md); both interfaces show **Press Play to resume**, then **Resuming…** until playback is confirmed. Widget commands keep the player minimized or closed, including when macOS reopens the running host after idle time. Only menu-bar **Open Player** opens or focuses the single player window. Widget artwork, labels, progress, padding, and background taps do nothing; playback buttons work without presenting the player. Resume prompts are centered beneath Play in both interfaces.

## Architecture and local data

```text
Android player → Android MediaSession → KDE Connect Android
    ↔ paired local-network connection ↔ KDE Connect Mac
    ↔ local D-Bus ↔ Remote Media host → shared snapshots/artwork → WidgetKit
```

Widget button intents run in the host process. Each accepted press enters a FIFO command queue; the widget extension does not spawn `dbus-send` or maintain its own persistent network connection.

Settings, snapshots and content-addressed artwork live in the configured App Group container. The development identifier is `7STVD262V9.remote-media`. Existing settings are migrated once from `~/Library/Application Support/RemoteMedia/`. No music files or audio streams are copied to the Mac by Remote Media.

## Current limitations

- WidgetKit controls rendering/reload timing. Track details and artwork can arrive later than in the app; instant synchronization is not guaranteed. Snapshots expire after five minutes without host publication.
- R9 volume requires both macros. If a notification is missed the step is lost. There is no retry or percentage fallback.
- Other device names use percentage commands. These can skip hardware levels or use stale readings.
- Symfonium may remove its media session after pausing. With the optional [MacroDroid resume bridge](docs/session-resume.md), the app and widget retain the last track and show **Press Play to resume**. Resume uses the paired KDE Connect network connection and requires no USB cable. Without that setup, start playback on Android.
- The host polls once per second and relies partly on KDE Connect's progress extrapolation. Long-running drift, refresh budgets, sleep/wake, reboot and network-loss recovery are not comprehensively validated.
- The queue preserves presses after host acceptance. It cannot recover clicks WidgetKit never delivers, and pending in-memory commands are discarded on app exit.
- Only the current Apple Silicon Mac / R9 / Symfonium combination has been tested. Other players may publish incomplete metadata or different control capabilities.

## Development and troubleshooting

If the widget remains a grey loading placeholder immediately after replacing a development app build, the old widget extension may still be running. Quit Remote Media, end **only its RemoteMediaWidget process** in Activity Monitor, then relaunch `/Applications/Remote Media.app`. The system will start a fresh extension. This recovered the widget after the menu-bar update; a reboot or global cache purge was not needed.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test
swift build
./scripts/build-app.sh
```

Opt-in R9 tests use ADB to read the actual 0–120 media level and send native steps through the Mac bridge. Connect only the intended R9 to ADB and KDE Connect, enable both macros, use active playback with safe output levels and leave the controls alone. Check the level after any failure.

```sh
REMOTE_MEDIA_LIVE_VOLUME=1 swift test --filter CommandQueueTests/testLiveR9TwoPressBurstWhenRequested
```

To inspect delivered commands:

```sh
/usr/bin/log stream --style compact --predicate 'subsystem == "com.sgorman71.remote-media" AND category == "WidgetCommands"'
```

A received ID should have a matching completion/failure. IDs reset when the host restarts. No failed command is automatically replayed. The `Startup` log category records whether the bundled running-app icon was applied.

More detail: [architecture](docs/architecture.md), [tools](docs/tooling.md), [validation](docs/validation.md), [widget acceptance tests](docs/widget-testing.md), and [initial POC](docs/poc-results.md).

## License

The [Personal Use License](LICENSE.md) covers the original app, widget and documentation. It allows household use and noncommercial development forks on GitHub. Third-party tools, artwork and media retain their own terms.
