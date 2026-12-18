# Architecture and intended product

Remote Media is a dedicated Mac remote for Android media playback. The product interface remains a small player and, in a subsequent phase, a desktop widget. Initial compatibility is constrained to this Mac and FiiO R9/Symfonium. Configuration and backend boundaries allow other devices/players without claiming untested support.

## Current flow

Symfonium → Android MediaSession → KDE Connect Android → encrypted KDE Connect network connection → existing Mac KDE Connect daemon → local D-Bus → RemoteMediaCore → SwiftUI.

`MediaBridge` defines discovery, reading state, transport commands, and seeking. `KDEConnectBridge` is an actor, keeping blocking child-process calls off the UI actor and serializing requests. It uses Process arguments, not shell interpolation. D-Bus reply calls have a 1.5-second timeout. The app discovers running sockets and does not spawn or kill backend services.

`MediaState` contains player identity, metadata, artwork URL, sampled position, duration, playing state, seek support, sample timestamp and availability. The UI samples once per second and interpolates its display between updates. Errors mark the last state unavailable and freeze progress. Each control rechecks the live player before sending a command; this reduces but cannot eliminate upstream races if a session disappears between calls.

Player selection is explicit. Device IDs are persisted locally, never compiled into the app. The first version uses one selected Android device and player. No broad plugin abstraction, audio streaming, library browser, or custom Android companion is introduced.

## Widget-ready boundary

`SharedStore` writes atomic JSON settings and playback snapshots to a configurable directory. App Intent definitions provide discrete previous/play/pause/next actions. These are preparation, not a working WidgetKit integration.

The next widget phase must:

1. Add an Xcode app/WidgetKit extension setup and provisioned App Group entitlements.
2. Point both processes at the group container; copy artwork into that container rather than storing a host-only cache path.
3. Route commands through the host app or a narrowly scoped helper. A sandboxed extension must not spawn Homebrew dbus-send or assume access to external D-Bus sockets.
4. Render snapshots and date-based progress; reload on meaningful state changes within WidgetKit budgets.
5. Show unavailable/stale state honestly. The host maintains the connection while running; widgets are not persistent network agents.

Until that phase, the floating app window supplies continuously updating desktop controls. No background login service is installed.

## Security and reuse

The implementation uses Apple frameworks and the existing KDE Connect installation. No third-party source was copied into this repository. Protocol/API behavior was informed by KDE Connect documentation and runtime introspection. GPL-licensed upstream code would require an explicit reuse/license decision; AirSync's modified-build restrictions make it unsuitable as an assumed reusable base.

The development app is unsandboxed and ad-hoc signed. Its chosen local executable runs with user privileges. Settings are local configuration, not credentials. The app does not read messages, contacts, or other KDE Connect plugins.
