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

## Widget refinement, version 0.3.0

- Release arm64 app/extension build, signature verification, Info.plist/project validation, and whitespace checks pass. The first icon-generation compile used the wrong transform API; corrected to NSAffineTransform. The missing-icon build failure is resolved.
- Default suite: 13 tests, one opt-in hardware test skipped, zero failures. New tests cover bounded artwork coalescing, late artwork reloads, single volume steps/bounds, volume parsing and decoding old snapshots without volume.
- The opt-in live R9 volume test passed separately through KDEConnectBridge: one-step change acknowledged and starting level restored. Android dumpsys confirmed media volume afterward. Native R9 down-button test changed 16 → 15; restored by one up press. Native volume changes did not immediately update KDE's cached value; this limitation is documented.
- The generated 512-pixel app icon was visually inspected. App icon bundles exact representations from 16 to 1024 pixels.
- Revised widget layout/black background and actual widget volume-button interactions remain for user acceptance. WidgetKit refresh latency cannot be eliminated by host reload requests.

## Rapid command queue, version 0.3.1

- Default suite: 16 tests, 2 opt-in hardware tests skipped, zero failures (14 ordinary tests pass). Added rapid mixed-command FIFO/no-overlap checks and failure counting/no-retry behavior, including settings captured per press and reuse after idle.
- Opt-in R9 burst test passed separately: two commands enqueued without waiting produced exactly two volume steps; two inverse commands restored the starting volume. All four were counted completed, with no failures.
- Signed arm64 Release build, SwiftPM compatibility build, installed bundle signature, plist/project and whitespace checks pass.
- Actual rapid widget event delivery remains user-tested. The queue test proves preservation after host acceptance, not delivery by WidgetKit. Received/completed/failed command logs were added for diagnosis.

## Charcoal background, version 0.3.2

- Replaced flat black widget fill with a subtle vertical charcoal-to-near-black gradient to approximate the supplied News/Calendar/Stocks reference. Exact desktop visual match remains for user confirmation.
- Fourteen ordinary tests passed; two opt-in hardware tests skipped. SwiftPM compatibility and signed arm64 Release builds passed. Source/installed signatures, plist/project validation and whitespace checks passed.
- Installed and registered the updated app/widget at `/Applications/Remote Media.app`. No live hardware command tests were needed for this visual change.

## App-side Dock icon assignment, version 0.3.3

- Bundled ICNS decoded correctly with valid 16–1024 pixel representations; AppKit reported the running installed host and correct icon metadata. The user's generic Dock tile remained unexplained by bundle metadata alone.
- Eighteen tests ran across core and app test executables: sixteen passed, two opt-in R9 tests skipped, zero failures. New tests cover icon names with/without extensions and missing metadata/resource behavior.
- SwiftPM build, signed arm64 Release build, source/installed signatures, plist/project validation and whitespace checks passed.
- Installed and launched `/Applications/Remote Media.app` 0.3.3; observed startup log `Bundled Dock icon applied: true` from the installed process. Widget registered as 0.3.3.
- Final Dock appearance remains for user visual confirmation. No global cache purge or reboot was performed; no R9 playback/volume changes were needed.

## Menu-bar host and public documentation, version 0.4.0

- Sixteen tests passed, two opt-in hardware tests skipped, zero failures. SwiftPM and signed arm64 Release builds pass.
- Installed app declares LSUIElement=true; AppKit reports activation policy 1 (accessory / no Dock tile). The player displayed live R9 metadata/progress during inspection and the process remained running during window-close checks. Actual widget interaction after closing remains a user acceptance check.
- Added owner-supplied widget and mini-player screenshots with relative README links. README local-link validation passes.
- Checked 91 historical Git blobs for common private-key/token patterns and sensitive filename types; no findings. This is a targeted pre-publication check, not a full security audit.

## Post-install widget recovery

After the menu-bar update, the user reported a grey WidgetKit loading placeholder. Logs showed successful App Group access and timeline generation, while the widget process predated the installed update. Restarting only Remote Media's widget extension and host loaded a fresh extension; the user confirmed the widget worked again. No source rollback, reboot, Dock reset or global widget cache deletion was required. End-to-end operation of the updated widget is now user-confirmed.

GitHub publication was verified: public anonymous README access, both screenshot assets present, main matching the local commit and only the owner's account listed with direct write access. Issues, discussions, wiki and projects are disabled; the repository is not archived so the owner can maintain it.

## Expired-session resume, version 0.5.0 (8)

- Internal Symfonium 16.0.0 logs confirmed a 15,000 ms foreground-stop timer after Pause, followed by session release and playback-service destruction. The app process survived. Debug logging was restored to Disabled after capture; private logs stayed outside Git.
- Added and enabled one MacroDroid macro, Remote Media Resume. Its exact KDE Connect notification trigger drives Control Media / Simulate Media Button / Play / Symfonium. Existing macros and Android permissions were unchanged. The single-macro export is committed under inbox/.
- The network bridge resumed an empty KDE Connect player list to confirmed Symfonium playback. Playback requests used KDE Connect, not ADB.
- `swift test`: 31 tests discovered; 28 passed and 3 opt-in hardware tests skipped, zero failures. Includes eight core resume/contract tests and two deterministic host resume tests. No new Swift compiler warnings in the final test log.
- `swift build`, `./scripts/build-app.sh`, and `git diff --check`: passed. Both host and WidgetKit extension build and sign as 0.5.0 (8).
- `REMOTE_MEDIA_LIVE_RESUME=1 swift test --filter ResumeModelTests.testLiveAppAndWidgetIntentResumeWhenRequested`: passed. Two real session-expiration cycles exercised the app model's Play and the actual PlayRemoteMediaIntent/host queue, verified player availability, confirmed playback and retained title, and left playback paused. The test restores its temporary legacy settings change and invokes no ADB commands.
- Installed the signed update and enabled Resume expired Symfonium sessions through the app's Connection sheet. The installed app visibly changed from Press Play to resume to Resuming… to Playing on Android, with live track details/artwork. After another Pause/expiry, the details remained, Play stayed enabled, and seek/skip were disabled.
- The desktop widget target compiled and its actual Play intent passed live integration testing. A direct desktop-widget click/visual acceptance test was not completed: the native UI tool selected another widget window. Shared snapshot/status and control eligibility are covered by tests.
- The user explicitly chose logical network-only validation rather than unplugging the cable. USB may remain attached; physical cable-disconnection testing is not claimed. Production playback has no ADB or wireless-debugging dependency.

## Single player window and widget refresh, version 0.5.1 (9)

- User screenshot showed three player windows and an old widget track. Process inspection found one host process, so these were multiple windows, not three app instances. The SwiftUI WindowGroup permitted duplicate player windows. Changed it to a named single-instance Window.
- The installed widget process had survived the earlier file replacement, and pluginkit listed five registered builds. Stopped only the exact installed host/extension processes, installed the signed patch, unregistered four development widget paths without deleting files, and selected the installed extension. Verification showed one selected 0.5.1 registration under /Applications.
- Reopened the installed app three times. Every call reused window ID player, and the Window menu contained one player entry instead of three. No source-matching unit test was added for framework scene behavior; this was tested in the running app.
- A new installed widget process replaced the stale process. Its logs reported successful shared-container access and a successful fresh systemMedium timeline request. No unrelated widgets or KDE Connect daemons were restarted.
- swift test: 28 passed, 3 opt-in hardware tests skipped, zero failures. swift build, signed host/widget build, code-signature verification, and git diff --check passed. Xcode emitted the previously documented CoreDevice/CoreSimulator compatibility diagnostics and a signed-binary stripping warning; the native macOS build succeeded.

## Menu-only presentation and centered prompts, version 0.5.2 (10)

- Removed widgetURL, the player URL handler, and CFBundleURLTypes. Replaced the automatic SwiftUI Window scene with a lazy single AppKit window controller called only by menu-bar Open Player; restoration is disabled. This preserves macOS 14 support without relying on newer scene-launch modifiers.
- Added a full-surface no-op AppIntent behind the controls, including the widget margins; static artwork/text/progress/status ignore hit testing. Controls retain background AudioPlaybackIntent execution. Resume/resuming text is centered beneath Play in the app and widget.
- swift test: 33 tests discovered, 30 passed, 3 opt-in hardware tests skipped, zero failures. New behavior tests verify no window before explicit menu opening, window reuse after repeated opens/close, a usable initial size, disabled restoration, and no window from the ignored-tap intent. The sizing assertion caught a zero-size initial layout; an explicit initial size fixed it before installation.
- The separate live app/widget-intent network resume test passed both expiration cycles and asserted that no player window was created. It uses no ADB playback commands and leaves playback paused.
- swift build and the signed host/widget build passed. FinderInfo metadata on generated artifacts initially blocked signing/verification; only that non-security metadata was removed with native xattr, then deep strict signature verification passed. No quarantine/security attributes were removed. Existing CoreDevice/CoreSimulator compatibility diagnostics remain unrelated to the successful macOS build.
- Installed and selected only /Applications version 0.5.2. The host runs without an initial player window. The updated extension logged successful fresh systemMedium timeline delivery. The native UI tool cannot attach to this windowless host; the user chose to inspect the final visual layout themselves and reported that it looks good. Direct hit testing of every desktop widget region is not independently claimed.
- Volume behavior was left unchanged at the user's request: without a live session, session-dependent volume controls remain unavailable.
