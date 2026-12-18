# Remote Media

A native SwiftUI mini-player that controls media playing on an Android device from a Mac. Audio stays on Android. The initial supported setup is this Mac, a FiiO R9 running Android 12, and Symfonium; device identifiers and player names are configurable for future compatibility.

## App and desktop widget

The app provides album artwork, title/artist/album, elapsed time/duration, seeking, previous/play/pause/next, connection status, and optional always-on-top. Medium and large desktop widgets use a subtle charcoal-to-near-black gradient background, tall artwork on the left, and now-playing details, date-based progress, playback controls and one-step volume buttons on the right. The app uses an already paired KDE Connect daemon and never launches another daemon.

## Requirements

- macOS 14+ as a build target; hardware validation currently covers this Mac only.
- Full Xcode (tested with 27.3 / Swift 6.4.4) and an Apple Development signing identity.
- This local Xcode project targets arm64 only, under team `7STVD262V9`. Other teams must change the project settings, App Group entitlements and Info.plist group identifiers together.
- KDE Connect on Mac and Android, paired and reachable on the same local network.
- Android KDE Connect Media Player Control enabled with notification-listener access.
- Homebrew `dbus` providing `/opt/homebrew/bin/dbus-send`; adjust the path in Connection settings for other installations.

Current POC tools: KDE Connect Mac 26.08.2, Android 1.37.6, D-Bus 1.16.6. ADB 37.0.3 is diagnostic-only, not required by the app.

## Build, test, run

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test
swift build
./scripts/build-app.sh
open '.build-output/xcode/Build/Products/Release/Remote Media.app'
```

Open `RemoteMedia.xcodeproj` in Xcode and choose the RemoteMedia scheme / My Mac. The signed Xcode build embeds the WidgetKit extension. `Package.swift` remains the core unit-test and app-only SwiftPM build path; it does not package a widget. The build script uses the existing Apple Development identity. The host is unsandboxed for local D-Bus access; the widget is sandboxed. This is a local development distribution, not an App Store build.

The committed Xcode project is reproducible with `python3 scripts/generate-xcode-project.py`; no third-party project generator is required. The script is the source of truth for target/build settings.

Start playback in Symfonium, open the app, and use Connection settings to select the paired device and player name. A sole reachable paired device is selected automatically. Leave the D-Bus address empty for discovery; an explicit address is available for troubleshooting. Existing KDE Connect pairing is reused; the app does not install tools or manage daemons.

The signed app migrates existing connection settings once from `~/Library/Application Support/RemoteMedia/` into `~/Library/Group Containers/7STVD262V9.remote-media/RemoteMedia/`. Shared snapshots and content-addressed artwork are written atomically there. The host reads KDE Connect's artwork cache; the extension reads only the shared copies. No audio or library is downloaded by this app.

## Add the desktop widget

The widget-enabled build is installed at `/Applications/Remote Media.app` on the current Mac. Keep Remote Media and the paired KDE Connect instance running. Closing the player window leaves its connection active; quitting the app stops synchronization.

1. Launch Remote Media and confirm the app displays the R9 track.
2. Right-click the desktop and choose Edit Widgets.
3. Search for Remote Media and add its medium or large widget.
4. Use the large center button for play/pause, adjacent buttons for previous/next, and outer speaker −/+ buttons for one R9 media-volume step per press.

The widget background opens the app. Its progress bar is a display, not a draggable seek control; use the app slider to seek. Controls use AudioPlaybackIntent to run in the host process. If the Android session disappears, start playback on Android to restore it.

See [widget testing](docs/widget-testing.md) for the pending manual acceptance checks.

## App icon

The original speaker-and-remote icon is bundled as `packaging/remote-media.icns`. At startup, the host explicitly assigns the declared bundled image to AppKit’s running application icon so Dock/Switcher display does not depend solely on static bundle registration. If the icon is missing or invalid, the existing runtime icon is preserved. Reproduce it with `./scripts/generate-icon.sh`; it uses AppKit, Python standard library and iconutil with no new dependencies.

## Known limitations

The initial backend uses `dbus-send` text output rather than a native D-Bus library. It polls once per second, interpolating position between samples. It relies on KDE Connect's own timing extrapolation. Symfonium may remove its paused media session; stale content remains visible but controls are disabled until playback is started on Android. Reconnect supports socket rediscovery but does not restart KDE Connect. Widget refresh is system scheduled, not a persistent per-second process. Host reload requests occur on meaningful state changes and at most every two minutes for a heartbeat; the system may delay them. A five-minute snapshot expiry disables stale controls. Long-run refresh-budget behavior is not verified.

See [tools](docs/tooling.md), [POC findings](docs/poc-results.md), and [validation](docs/validation.md).

Artwork reloads coalesce a track change with its artwork for up to 0.8 seconds after first observation; a late artwork arrival requests another reload. WidgetKit still controls delivery latency. KDE Connect can temporarily retain a stale volume value after native R9 knob/button changes; one-step buttons use the reported remote level, wait for acknowledgement, and are serialized within the host intent bridge. No automatic volume changes are made during polling.

## Rapid widget presses

Widget intents enqueue commands into the running host and return immediately after acceptance. A retained FIFO queue sends each accepted command once, in order; volume acknowledgement stays in the worker. Track/artwork refresh happens independently and does not hold the widget intent open. Closing the window keeps the host/queue alive; quitting stops them and discards any pending in-memory commands.

To diagnose missed presses, run:

```sh
/usr/bin/log stream --style compact --predicate 'subsystem == "com.sgorman71.remote-media" AND category == "WidgetCommands"'
```

Each delivered/accepted press logs `received id=…`, followed by `completed` or `failed` with the same ID. IDs and counts reset when the host restarts. No retry occurs automatically. A click without a `received` entry was not accepted by this process; that may indicate WidgetKit delivery or an earlier intent failure. Completed means the bridge returned successfully, including volume acknowledgement for volume commands; it does not prove a next/previous track transition. Actual rapid widget clicking still needs user verification.
