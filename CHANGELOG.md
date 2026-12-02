# Changelog

## 0.4.0 (unreleased)

### Added
- A short overlay showing the desktop's icon and name after every switch. It can be turned off in Settings.
- Intel Mac support (universal build).

### Changed
- New bundle identifier `io.github.abrahamalfie41.DeskNames`. Desktop names and shortcuts carry over automatically, but macOS asks for **Accessibility** access again, and **Open at Login** must be re-enabled.
- DeskNames checks for desktop changes less often in the background (every 5 seconds instead of every second), and still every second while its windows are open.

### Developer
- A Swift Testing suite (`swift test` or `tools/run_tests.sh`) replaces the `--check-features` and `--check-routing` flags.
- CI runs on every push and pull request.
- Code split into `App/`, `Spaces/`, `Shortcuts/`, `Storage/`, `UI/`, and `Support/`, with `DesktopStore`, `ShortcutCoordinator`, and a shared `Poll` helper taken out of `AppDelegate`.
- The version comes from the release tag instead of being hard-coded.

## 0.3.0
- ⌘0 desktop search, ⌥Tab desktop switcher, ⇧⌘0 new-desktop form, and removing desktops through Mission Control.
- Customisable shortcuts, Open at Login, and a Help window.
- Distributed as a DMG through GitHub Releases.

## 0.2.0
- Desktop panel with per-desktop icons and colours, and the active desktop's icon in the menu bar.

## 0.1.x
- Naming desktops and jumping directly to one using macOS's "Switch to Desktop N" shortcuts.
