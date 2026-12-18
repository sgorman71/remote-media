# Symfonium R9 media bridge POC

Tested on FiiO R9, Android 12, connected over USB for diagnostics and Ethernet for KDE Connect traffic.

Installed: Android Platform Tools 37.0.3, KDE Connect Android 1.37.6 (F-Droid), KDE Connect Mac 26.08.2 (Homebrew), D-Bus 1.16.6 diagnostic tools. Enabled KDE Connect notification-listener access and paired the R9 with this Mac.

## Verified on the Mac

- Player identity: Symfonium.
- Title, artist, album: Mr. Nasty Time / Halfway to Gone / Halfway to Gone; then Bad Man / Freedom Hawk / Freedom Hawk.
- Duration: 248000 ms; then 366000 ms.
- Artwork: transferred as local JPEG; first image 1080 x 1080, saved alongside this report.
- Position: advanced from 19737 to 29207 ms over approximately 9.47 seconds.
- Pause: Mac received isPlaying=false and position=28805, exactly matching Android's paused position.
- Seek: setting position=60000 during playback produced Android state position=60000, then Mac position=68093 after approximately eight seconds.
- Next: updated title, artist, album, duration, artwork URL and position on Mac.
- Screen dozing: remote pause succeeded; metadata, artwork path and paused position remained available. Remote resume verified afterward.

## Limitations and failure

The Mac launcher initially failed D-Bus service activation; launching its daemon directly established discovery and pairing. One seek attempt after Symfonium's paused media session disappeared caused the Mac daemon to disconnect/exit. Restarting the daemon and resuming playback restored operation; active seek passed. Root cause has not been established. The client must treat absent sessions as unavailable and disable stale controls.

Progress shown by KDE Connect may be locally extrapolated; this test establishes usable advancing position plus seek/state synchronization, not an Android push event every second. Long-duration drift and reconnect tests remain outstanding.

No custom app code was written. Mac sleep/wake, network loss, reboot persistence, long screen-off operation, previous-track behavior and comprehensive artwork edge cases were not tested.

## Recommendation

Proceed with a dedicated Mac mini-player using the proven media-session bridge. Keep KDE Connect as the initial backend, isolate its connection handling, guard absent sessions, and cache the last track with a clear unavailable state. Decide whether to retain the Mac daemon or implement the media protocol directly after reviewing its launch/recovery behavior. Symfonium's intent API remains a possible fallback to resume an expired session.

Playback left paused after testing. KDE Connect remains installed, paired, and permitted notification-listener access on the R9. No volume changes were made.
