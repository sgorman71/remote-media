# Desktop widget acceptance testing

## Verified automatically / through the host

- Native arm64 Debug app and embedded widget extension build successfully.
- Extension registers with PlugInKit as `com.sgorman71.remote-media.widget` version 0.2.0.
- Installed host runs and receives live Symfonium artwork, metadata and progress from the R9.
- Tests cover parsing, progress, persistence, widget expiry/reload decisions and shared artwork paths.

## Pending user tests

The user elected to perform desktop widget interaction tests. Computer Use access to Notification Center was denied, so registration and host operation must not be reported as successful widget rendering or button execution.

1. Open `/Applications/Remote Media.app`, start Symfonium playback on the R9, and confirm the mini-player is live.
2. Add Remote Media from the desktop Edit Widgets gallery (medium and large sizes).
3. Confirm artwork, track title, artist, album and duration match the R9. Watch elapsed time and progress advance.
4. Click Pause. Confirm audio pauses on the R9 and the widget changes to Play with frozen progress. Click Play and verify resume.
5. Click Next. Confirm track details/artwork/duration update and progress resets. Click Previous; Android may restart the track rather than select the preceding track.
6. Close the mini-player window. Confirm widget controls still work while the host process remains running.
7. Stop/quit the host and verify stale controls become unavailable after the five-minute lease, subject to system timeline delivery. Open the host again and verify recovery.
8. Check both layouts for clipping, unwanted app activation and delayed state changes.

Record observed issues before claiming widget acceptance. Long-duration refresh budgets, network loss, sleep/wake, reboot and other devices remain unverified.

## Refinement acceptance

The user supplied a screenshot confirming the first widget's artwork, details and progress rendering. They observed an artwork-update delay. The new 0.3.0 build adds the black background, full-height left artwork and right-side details/progress/controls, plus an app icon. Verify layout at both sizes, app icon in Dock/gallery, late artwork behavior and one-step volume buttons. Rendering of the revised layout and the actual widget volume buttons has not been independently exercised through Computer Use.

For MacroDroid volume, follow the README setup and verify one R9 hardware level per isolated click and two per double click with active playback and safe output levels. Verify both directions and restore the starting level. Queue completion means dispatch only. Check the R9 directly because its percentage can remain unchanged after a step.

The opt-in tests require the same sole R9 on ADB and KDE Connect. ADB measures hardware levels only. Leave other controls idle. The first core integration test is:

```sh
REMOTE_MEDIA_LIVE_VOLUME=1 DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --filter WidgetTests/testLiveR9VolumeWhenRequested
```

It uses the sole paired reachable device, lowers volume one step (skips at zero), and restores the starting value. Use only with the intended R9 connected. If it fails, inspect the R9 volume before retrying.

## Rapid-press acceptance (0.3.1)

With the host open, rapidly click volume up twice, then down twice. Confirm exactly two R9 steps in each direction. Repeat for a larger burst and for next/previous where practical. Watch WidgetCommands logs (README) for one received ID per delivered press and one matching completion/failure. Missing received IDs indicate that a click did not enter the queue. The queue/core integration test passed, but actual macOS widget event delivery still requires this manual test.

```sh
REMOTE_MEDIA_LIVE_VOLUME=1 DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --filter CommandQueueTests/testLiveR9TwoPressBurstWhenRequested
```

The hardware test queues two down presses immediately (skips below two), verifies a two-step result, then queues the inverse pair to restore the starting value. It does not synthesize widget clicks.

## Background comparison (0.3.2)

Compare Remote Media alongside News/Calendar/Stocks in dark appearance. The flat black fill is replaced by a subtle vertical charcoal-to-near-black gradient, retaining the system border. Exact visual matching remains for user confirmation on the desktop.

## Menu-bar host acceptance

The app runs from the menu-bar speaker icon, without a Dock tile. Close the player window and confirm widget updates/commands continue; use Open Player in the menu to reopen it. Quit Remote Media intentionally stops synchronization. The installed accessory activation policy was verified; end-to-end closed-window widget operation remains for user testing.

## Idle-time window activation regression

Minimize the player, wait several minutes, then press Next in the widget. Confirm the track changes while the player stays minimized. Repeat with the player closed and with each transport/volume button. Repeat after sleep/wake. Confirm artwork, title, artist, album, progress, status, padding, and background taps leave the player closed. Confirm only menu-bar **Open Player** opens it. Automated tests verify the reopen delegate refuses default presentation and all six command intents keep foreground launch disabled; actual WidgetKit idle-time delivery remains a manual check.

## Expired Symfonium session

Install the [resume macro](session-resume.md) and enable the Mac connection setting. Pause and wait at least 20 seconds. Confirm both app and widget retain the track/artwork, show Press Play to resume, enable Play, and disable seek/skip/volume. Press Play in each interface in separate expired-session cycles; expect Resuming… followed by confirmed playback. Disable the macro for a failure check: expect a retryable confirmation error, not a disconnected-device state. Restore the macro afterward. For a physical no-USB test, unplug the cable and repeat while KDE Connect remains reachable over the network. Logical network-only testing does not establish that a cable was physically unplugged.

## Menu-only player presentation (0.5.2)

Launch the host and confirm no player opens. Use menu-bar Open Player, verify the resume prompt is centered under Play, then close the window. Test enabled and unavailable controls and non-control widget areas; none should open or foreground the player. Repeat with the host not running to check cold widget-intent launches. Open Player must create one window and reuse it after closing/reopening. Confirm Press Play to resume and Resuming… are centered in both widget sizes. The user chose to inspect the visual layout themselves; automated tests cover lazy creation, reuse, no-op taps, intent foreground settings, and real network playback with no window creation.
