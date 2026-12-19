# Resume an expired Symfonium session

Symfonium 16.0.0 on the tested FiiO R9 releases its Android media session roughly 15 seconds after Pause. Remote Media treats this as an inactive player on a reachable device. It retains the last track details and artwork, freezes progress, and shows **Press Play to resume** in both the app and widget. Previous/next, volume, and seek remain disabled until a live session returns.

## Set up the Android bridge

1. Keep KDE Connect paired and reachable on both devices. Its Ping plugin and Android notifications must be enabled.
2. Install MacroDroid from its official source if it is not already installed. MacroDroid needs notification access to detect KDE Connect notifications. This is an additional Android dependency for expired-session resume, not for normal playback controls.
3. Import [remote-media-resume.macro](../inbox/remote-media-resume.macro) into MacroDroid and enable **Remote Media Resume**. Do not import a second copy if the macro is already installed.
4. Verify its trigger is **Notification Received**, restricted to KDE Connect (`org.kde.kdeconnect_tp`), with the exact, case-sensitive text `remote-media:play:symfonium:v1`. Regular expressions are off; duplicate suppression is off so a later Play press works again.
5. Verify its action is **Control Media → Simulate Media Button → Play → Symfonium**. It targets `app.symfonik.music.player`, rather than toggling the foreground player or requiring an existing media controller. No shell action, arbitrary command, new network listener, or cloud webhook is used.
6. In the Mac app's Connection settings, enable **Resume expired Symfonium sessions** and choose **Save & connect**. The fallback is opt-in, applies only to the configured player name `Symfonium`, and uses the shared settings for both the app and widget.

This Mac/R9 already had MacroDroid and notification access. The setup added only the named macro and enabled the Mac setting; it did not change the existing display-timeout macros or grant new Android permissions.

## How Play works

With a live session, Play uses normal KDE Connect media control. Without one, an opted-in Play sends one fixed Ping message through the existing paired KDE Connect connection. MacroDroid receives the notification and dispatches native Android Play specifically to Symfonium. KDE Connect displays a notification on the R9 for this request.

The app and widget publish **Resuming…** while the host waits for the configured player to become available and report playback. A successful D-Bus call or sent notification is not treated as playback confirmation. The bridge checks up to 50 times at 100 ms intervals; D-Bus call time adds to that wait. It sends no automatic repeat Ping. If playback is not confirmed, a visible error invites another Play press. The R9 remains connected if it is still reachable.

When the R9 is unreachable or unpaired, no resume request is sent. Controls are disabled and the app reports the connection problem. A widget snapshot whose five-minute lease expires also disables Play and asks to open the player from the menu bar. The host must keep running for fresh widget state and commands.

## Compatibility and limits

Old connection files and playback/widget snapshots remain readable. New optional fields carry resume availability, pending/error status, and device identity. Cached metadata is not reused across different configured devices or players. Existing settings keep fallback disabled until explicitly enabled.

The extension continues to run no child processes. Its AudioPlaybackIntent sends the press to the host queue. The host and app use one KDE Connect bridge. USB/ADB is used only for setup and diagnostics, never by production playback code. There is no wireless ADB dependency either.

The current macro is intentionally Symfonium-specific. Other players retain normal live-session controls but need their own validated resume transport before this fallback can support them. Notification delivery, MacroDroid being disabled, or Android background restrictions can prevent a request from executing; Remote Media reports an unconfirmed resume rather than assuming success.

## Validation

- `swift test`: deterministic tests cover old JSON, inactive sessions, cached metadata, status transitions, a single network request, actual playback confirmation, timeout/retry, malformed state, unpaired/unreachable devices, and disabled/unsupported fallback.
- `swift build` and `./scripts/build-app.sh`: compile the host, shared core, and signed WidgetKit extension.
- `REMOTE_MEDIA_LIVE_RESUME=1 swift test --filter ResumeModelTests.testLiveAppAndWidgetIntentResumeWhenRequested`: uses saved legacy R9 connection settings, temporarily enables fallback in that test process, exercises the real app model and actual widget Play intent after two session expirations, restores the prior settings, and leaves playback paused. Requires the installed Android macro. It issues no ADB commands.

The user requested logical network-only validation rather than physically removing the USB cable. Report those results separately from a physical cable-disconnection test.

## Player presentation

Widget controls never present the player window, including when macOS starts the host to execute an intent. Non-control taps are no-ops; the player-opening URL route has been removed. Use only menu-bar Open Player to show the player. Press Play to resume and Resuming… are centered directly below Play in both interfaces.
