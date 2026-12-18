# Working in Remote Media

- Purpose: a dedicated macOS remote for media playing on Android. Current hardware validation is this Mac and FiiO R9 with Symfonium.
- Native SwiftUI app; shared Foundation core. No external Swift dependencies.
- Use Xcode explicitly: `export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.
- Verify changes with `swift test`, `swift build`, and `./scripts/build-app.sh`.
- Keep connection and playback logic in `Sources/RemoteMediaCore`; views in `Sources/RemoteMedia`.
- Never start, terminate, or duplicate KDE Connect daemons automatically. Disable commands when sessions are unavailable.
- Keep README and docs current. Put scripts in `scripts/`, notes in `docs/`, exports in `inbox/`.
- Widget work must share playback state and commands; it must not assume a continuously running widget extension.
