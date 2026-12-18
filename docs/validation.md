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

## Widget phase

- Eight unit tests pass: the original four plus widget expiry, meaningful reload decisions, shared artwork copying/path validation, and missing-artwork handling.
- Native arm64 Debug and Release Xcode builds pass after aligning app, extension and core architecture. Earlier signing/team-ID and architecture failures are resolved.
- App and embedded widget binaries report arm64. Release signatures and installed bundle verify successfully. The widget is sandboxed with App Group `7STVD262V9.remote-media`.
- PlugInKit registers `com.sgorman71.remote-media.widget` version 0.2.0.
- Final Release host installed at `/Applications/Remote Media.app`; observed live High Strangeness / Mothership / High Strangeness, artwork, progress and Playing on Android status.
- Info.plist/entitlements validation, SwiftPM build and whitespace checks pass. Xcode's pre-existing CoreDevice/CoreSimulator compatibility diagnostics do not block native macOS builds.
- Direct shell inspection of the protected App Group container was denied by macOS. Host publication reports no sync error, but independent filesystem inspection was not completed.
- Actual desktop widget rendering, button routing and both layouts remain pending user testing. Notification Center Computer Use access was denied; the user elected to test the widget personally. Follow `docs/widget-testing.md`.
- Playback remains running for user testing. No extra KDE Connect daemon was started.
