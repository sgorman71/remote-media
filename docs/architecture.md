# Architecture and intended product

Remote Media is a dedicated Mac remote for Android media playback. The product interface remains a small player and, in a subsequent phase, a desktop widget. Initial compatibility is constrained to this Mac and FiiO R9/Symfonium. Configuration and backend boundaries allow other devices/players without claiming untested support.

## Current flow

Symfonium → Android MediaSession → KDE Connect Android → encrypted KDE Connect network connection → existing Mac KDE Connect daemon → local D-Bus → RemoteMediaCore → SwiftUI.

`MediaBridge` defines discovery, reading state, transport commands, and seeking. `KDEConnectBridge` is an actor, keeping blocking child-process calls off the UI actor and serializing requests. It uses Process arguments, not shell interpolation. D-Bus reply calls have a 1.5-second timeout. The app discovers running sockets and does not spawn or kill backend services.

`MediaState` contains player identity, metadata, artwork URL, sampled position, duration, playing state, seek support, sample timestamp and availability. The UI samples once per second and interpolates its display between updates. Errors mark the last state unavailable and freeze progress. Each control rechecks the live player before sending a command; this reduces but cannot eliminate upstream races if a session disappears between calls.

Player selection is explicit. Device IDs are persisted locally, never compiled into the app. The first version uses one selected Android device and player. No broad plugin abstraction, audio streaming, library browser, or custom Android companion is introduced.

## Desktop widget

`RemoteMedia.xcodeproj` embeds a sandboxed WidgetKit extension in the signed, unsandboxed host. Both link the local RemoteMediaCore package product. All native targets build for arm64 on this Mac. The SwiftPM manifest also exposes an app-only executable and core tests.

Both targets use the macOS team-prefixed App Group `7STVD262V9.remote-media`. The host migrates existing legacy settings without deleting them. `SharedStore` atomically publishes state and content-addressed artwork into the group container. Artwork stays available to sandboxed widget rendering without access to KDE Connect's cache. Current/previous artwork is retained; other artwork is pruned only after a day to avoid breaking in-flight timelines.

`MediaProvider` reads snapshots and supplies a future expiry entry. Widgets show metadata and date-based progress while playing; paused/unavailable progress is fixed. Five-minute snapshot expiry marks stale content unavailable. The host publishes each poll, but requests timeline reloads only for track/artwork/state changes, meaningful seek corrections or a two-minute heartbeat. WidgetKit retains scheduling discretion and may delay refreshes.

Shared `AudioPlaybackIntent` types are compiled into app and extension. Apple routes them to the host process for execution; the extension's conditional implementation rejects execution rather than launching a child process. The host accepts each delivered press into a retained queue, which rechecks the selected media session, sends the command and publishes refreshed state. No settings or D-Bus executable is run in the widget process. The user confirmed widget rendering and observed track/artwork updates in the first installed widget. Updated layout and volume-button interaction remain pending user acceptance testing.

The app delegate owns the connection task independently of windows. Closing a window keeps synchronization alive; quitting the app stops it. No login service or KDE Connect daemon is started. Widget background taps are consumed by a no-op intent. The host has no player URL scheme or automatic window scene; only the menu-bar action presents the player. The progress bar does not seek; seeking remains in the mini-player.

## Security and reuse

The implementation uses Apple frameworks and the existing KDE Connect installation. No third-party source was copied into this repository. Protocol/API behavior was informed by KDE Connect documentation and runtime introspection. GPL-licensed upstream code would require an explicit reuse/license decision; AirSync's modified-build restrictions make it unsuitable as an assumed reusable base.

The widget-enabled development app and extension use the existing Apple Development identity; only the host is unsandboxed. Its chosen local executable runs with user privileges. Settings are local configuration, not credentials. The app does not read messages, contacts, or other KDE Connect plugins.

## Widget refinement

The medium layout reserves the full available content height for the artwork on the left. The right side contains title/artist/album, progress/time and five controls (volume down, previous, play/pause, next, volume up). The large widget uses the same split with a proportional artwork column. Artwork fills its column and can crop in a tall large widget. Background is a vertical charcoal-to-near-black gradient (white levels 0.14 → 0.075 → 0.025), is not removable, and retains the system widget border; primary content is white with subdued white secondary text.

`WidgetReloadPolicy` defers the first new-track reload for at most 0.8 seconds if artwork is still missing or unchanged. New artwork releases that reload immediately; missing artwork cannot defer metadata indefinitely. A later artwork arrival still reloads. Track commands trigger a separate short artwork refresh task after execution; widget intents do not wait for that task. Scheduling delays remain under WidgetKit's control.

The paired device name FiiO R9 selects native volume automatically, ignoring case and surrounding whitespace. Missing names block volume commands. The host publishes nativeVolume in MediaState so the widget ignores cached percentage bounds for that device. The R9 supports 0–120, and 0% can mean level 1. For each active-session volume command the bridge sends one exact KDE Connect Ping (remote-media:volume:up:v1 or remote-media:volume:down:v1). MacroDroid runs Volume Up/Down. A 180 ms pause spaces queued notifications. Completion indicates local dispatch only. There is no percentage fallback or automatic retry. Other devices retain percentage writes and acknowledgement polling.

## Command acceptance and execution

`MediaCommandQueue` is a shared-core actor retained by `HostServices`. Its enqueue call snapshots the connection settings and assigns a monotonically increasing per-process ID. A single drain task awaits one bridge send at a time, preserving accepted order across actor suspension. The bridge retains acknowledgement and bounds for percentage writes, while the intent returns immediately after queue acceptance. There is no debounce, merge, automatic retry or fire-and-forget network command tied to an intent's lifetime.

Each result is logged with receipt/completion/failure counts. Failures are shown in host status, and subsequent queued commands are still attempted once; no failed command is replayed. The completion callback performs a single host refresh. Next/previous schedule a cancellable late-artwork task without delaying the queue for an entire refresh burst. The normal host polling loop continues.

Commands live in memory, not a persistent replay log. Quitting the host discards pending work. This change cannot recover clicks that WidgetKit never delivers; receipt logging separates that case from commands accepted but not completed.

## Running application icon

Finder successfully loaded the ICNS, and NSRunningApplication reported the correct installed bundle/icon, but the user still observed a generic Dock tile after full restarts. This does not establish the exact Dock-side root cause. The host now explicitly resolves CFBundleIconFile from its own bundle and assigns the valid image to NSApplication.applicationIconImage in applicationDidFinishLaunching. Missing metadata/resources do not overwrite the existing icon. The widget has no startup icon override.

The assignment is logged under subsystem `com.sgorman71.remote-media`, category `Startup`, as a success Boolean. This confirms app-side execution, not the final Dock rendering. The image remains bundled for Finder, Launch Services and initial launch presentation.

## Menu-bar lifecycle (0.4.0)

The signed host declares LSUIElement and runs with accessory activation policy, without a Dock tile. A SwiftUI MenuBarExtra provides Open Player and Quit Remote Media. The only scene is MenuBarExtra. A lazy PlayerWindowController creates one AppKit window hosting the existing SwiftUI PlayerView only when Open Player is chosen from the menu bar. It reuses that window and disables restoration. Cold host launches, reopen events, and widget intents do not create or present a player. The application delegate retains the connection task independently of windows and declines termination when the last window closes. Quitting the host terminates its polling and in-memory command queue; no separate daemon/login item is installed.

## Expired-session resume

A reachable device with no configured player session produces an inactive MediaState instead of a transport failure. Optional canResume/isResuming/statusMessage/deviceID fields preserve compatibility with old snapshots. The host retains cached track metadata for the same device/player and publishes the same control status to the widget. Only Play is enabled while inactive. Fresh device isReachable/isPaired properties gate all commands, including fallback; cached MPRIS data alone is insufficient.

Opted-in Symfonium Play sends one fixed KDE Connect Ping to the Android Remote Media Resume macro. Its targeted native Android Play action recreates Symfonium's session. The bridge confirms configured-player playback before success, with bounded polling and no automatic command retry. Both host UI and widget queue use one bridge; widget queue start/completion callbacks publish pending and final state without foregrounding the player. Widget snapshot expiry revokes resume availability. See [session-resume.md](session-resume.md) for setup, timeout behavior, and validation.

## Passive widget surface and prompt alignment (0.5.2)

The widget contains a full-surface plain AppIntent button behind the transport controls. Its IgnoreWidgetTapIntent does nothing and never requests foreground launch. Static artwork, metadata, progress and status views do not intercept hit testing. System content margins are applied inside this surface so margin taps are covered without changing the content layout. There is no widgetURL and no registered player-opening URL scheme. AudioPlaybackIntent controls retain host background execution. Both resume prompts are centered under the central Play control.
