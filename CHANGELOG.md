# Changelog

## Unreleased

## 1.0.0 (build 11)

### Changed

- Aligned the macOS app and widget at version 1.0.0, build 11.
- Documented personal use, household sharing and noncommercial GitHub contributions in the [Personal Use License](LICENSE.md).

### Added

- Validate the Swift package, watchdog tests and unsigned app and widget build in CI (`bf5fca9`).

## Selected project history

### Added

- Added a separately installed, opt-in watchdog for recovering KDE Connect on the FiiO R9 (`7453abc`).
- Enabled single-step widget volume adjustments through MacroDroid (`4d60cc6`).

### Fixed

- Kept widget commands from reopening the player window (`588d42c`).
- Restored playback when a Symfonium session expires, using the configured KDE Connect bridge (`e920421`).
