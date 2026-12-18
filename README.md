# Remote Media

A native SwiftUI mini-player that controls media playing on an Android device from a Mac. Audio stays on Android. The initial supported setup is this Mac, a FiiO R9 running Android 12, and Symfonium; device identifiers and player names are configurable for future compatibility.

## Current app

Album artwork, title/artist/album, elapsed time/duration, seeking, previous/play/pause/next, connection status, and optional always-on-top. The app uses an already paired KDE Connect daemon and never launches another daemon.

## Requirements

- macOS 14+ as a build target; hardware validation currently covers this Mac only.
- Full Xcode (tested with 27.3 / Swift 6.4.4).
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
open '.build-output/Remote Media.app'
```

Open `Package.swift` in Xcode to edit and run the package. The script makes an ad-hoc signed development app bundle. This is not an App Store/sandboxed distribution build.

Start playback in Symfonium, open the app, and use Connection settings to select the paired device and player name. A sole reachable paired device is selected automatically. Leave the D-Bus address empty for discovery; an explicit address is available for troubleshooting. Existing KDE Connect pairing is reused; the app does not install tools or manage daemons.

Settings and atomic playback snapshots are stored under `~/Library/Application Support/RemoteMedia/`. Artwork is read from KDE Connect's local cache. No audio or library is downloaded by this app.

## Desktop widget direction

This phase provides a reusable core, Codable playback snapshots, configurable shared storage, and App Intent command definitions. It does **not** yet include a WidgetKit extension or promise Shortcuts discovery from the development bundle. The next phase adds a provisioned App Group, widget target, cached shared artwork, and host-routed commands. See [architecture](docs/architecture.md).

## Known limitations

The initial backend uses `dbus-send` text output rather than a native D-Bus library. It polls once per second, interpolating position between samples. It relies on KDE Connect's own timing extrapolation. Symfonium may remove its paused media session; stale content remains visible but controls are disabled until playback is started on Android. Reconnect supports socket rediscovery but does not restart KDE Connect. Live-widget refresh is system scheduled, not a persistent per-second process.

See [tools](docs/tooling.md), [POC findings](docs/poc-results.md), and [validation](docs/validation.md).
