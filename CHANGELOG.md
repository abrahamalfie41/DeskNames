# Changelog

## 0.4.4

### Added
- Hold ⌥ in the panel and point at a desktop to show a × button that removes it, as in Mission Control. It removes the desktop right away; right-click and the editor still ask first.

### Changed
- After you create a desktop, DeskNames switches to it instead of opening the panel.

## 0.4.3

### Changed
- New default shortcuts: ⌥Space opens search (was ⌘0) and ⌥⇧Space creates a desktop (was ⇧⌘0). Shortcuts you set yourself in Settings are kept.

## 0.4.2

### Fixed
- In the search list, hovering over a row with the mouse no longer scrolls the list, only arrow keys and typing scroll it now.

## 0.4.1

### Fixed
- The desktop-name overlay stopped appearing after DeskNames had been running for a few days. The app reused one overlay window, and after a while macOS stopped showing that window on the active desktop. DeskNames now creates a fresh overlay for every switch. This replaces the App Nap explanation given in 0.4.0, which turned out not to be the cause; the App Nap opt-out stays as a precaution.

### Developer
- The log now records, 0.2 s after each switch, whether the overlay is actually on the active desktop and visible.

## 0.4.0

### Added
- The panel shows the apps open on each desktop, and apps assigned to all desktops in a separate "On all desktops" section. Unnamed full-screen Spaces are named after their app.
- A short overlay showing the desktop's icon and name after every switch. It can be turned off in Settings.
- Intel Mac support (universal build).
- A new app icon: a screen showing three desktops, with a name tag. It's drawn in code (`tools/draw_icon.swift`), so it's crisp at every size.

### Changed
- New bundle identifier `io.github.abrahamalfie41.DeskNames`. Desktop names and shortcuts carry over automatically, but macOS asks for **Accessibility** access again, and **Open at Login** must be re-enabled.
- DeskNames checks for desktop changes less often in the background (every 5 seconds instead of every second), and still every second while its windows are open.

### Fixed
- The desktop-name overlay could stop appearing after DeskNames had been running for a while, because macOS's App Nap delayed the desktop-switch notification. DeskNames now opts out of App Nap, and a switch made while the overlay is fading out no longer hides the new overlay.

### Developer
- Diagnostic messages in the macOS log: `log stream --predicate 'subsystem == "io.github.abrahamalfie41.DeskNames"'`.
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
