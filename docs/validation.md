# Validation

## Build and automated checks

- Xcode 27.3 (27C47), Swift 6.4.4, arm64 Mac, macOS 27.3.
- `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test`: four tests passed, zero failures. Covers D-Bus escaping/Unicode/scalars, state validation, paused/stale progress, interpolation/clamping, and settings/snapshot persistence.
- `./scripts/build-app.sh`: release compilation and ad-hoc bundle signing passed.
- `plutil -lint packaging/info.plist`: passed.
- `git diff --check`: passed.
- No separate linter is configured; compiler diagnostics and whitespace checks were used.

## SwiftUI app smoke test against R9

The built app automatically discovered the existing paired KDE Connect session and sole reachable FiiO R9. It did not launch another daemon.

- Displayed Bad Man / Freedom Hawk / Freedom Hawk with artwork, 6:06 duration and advancing position.
- Pause button produced Paused on Android and a stable position; Play resumed advancing progress.
- Interacting with the seek slider moved playback to roughly the middle of the track, with the displayed position updating afterward.
- Next button changed to Mutation/Transformation / Unida / Drifting in the Endless Void, updated artwork, reset position, and changed duration to 7:31.
- Previous button restarted the current track, consistent with Android media-session previous behavior.
- Settings displayed FiiO R9 and Symfonium. Temporarily selecting a nonexistent player disabled transport/seek controls, froze progress and displayed an unavailable-session message. Restoring Symfonium recovered the live state.
- App remained open; playback left paused on the final tested track. Volume was not modified.

## Remaining checks

Long-duration progress drift, actual network-loss recovery, Mac sleep/wake, R9 reboot and other hardware/player combinations are not validated. The initial protocol-only POC verified dozing-screen controls, but that check was not repeated through this app. The upstream daemon's absent-session seek crash remains a risk despite the app's live-session preflight. Widget extension signing, App Group sharing, App Intent discovery, host routing and widget refresh behavior are not yet implemented or tested.
