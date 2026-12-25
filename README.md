<p align="center">
  <img src="Resources/AppIcon.png" width="128" alt="DeskNames app icon">
</p>

<h1 align="center">DeskNames</h1>

<p align="center">
  <a href="https://github.com/abrahamalfie41/DeskNames/actions/workflows/ci.yml"><img src="https://github.com/abrahamalfie41/DeskNames/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
</p>

**Name your Mac's desktops and jump between them.** macOS only calls them "Desktop 1, 2, 3…". DeskNames is a small native menu bar app that lets you call them *Work*, *Study*, or *Music*, and get to any of them in a keystroke.

<p align="center">
  <img src="docs/media/search.gif" width="760" alt="Pressing Option-Space, typing “tra”, and jumping to the Travel desktop, where its name appears briefly">
</p>

## Features

- **Names, icons, and colours** for every desktop, shown in the menu bar.
- **See what's open where**: the panel shows the apps on each desktop, plus apps set to appear on all desktops.
- **Jump straight to any desktop** from the panel, with macOS's own slide animation.
- **Search** desktops by name with **⌥Space**.
- **⌥Tab desktop switcher**: hold ⌥ and press Tab to cycle through recent desktops, like ⌘Tab for apps.
- **Create a desktop** with **⌥⇧Space**, name it, and go straight to it. Remove desktops from the panel.
- **Desktop name on switch**: a brief overlay shows where you've landed.
- Customisable shortcuts and **Open at Login**.

No network access, no third-party code, and no need to turn off System Integrity Protection.

## See it in action

<table>
  <tr>
    <td width="36%" rowspan="2" align="center">
      <img src="docs/media/panel.png" alt="The DeskNames panel listing six named desktops with their icons and open apps"><br>
      <b>Every desktop at a glance</b>
    </td>
    <td align="center">
      <img src="docs/media/switcher.gif" alt="Holding Option and pressing Tab to pick a recent desktop"><br>
      <b>Flip between recent desktops</b> with ⌥Tab
    </td>
  </tr>
  <tr>
    <td align="center">
      <img src="docs/media/create.gif" alt="Naming a new desktop Thesis, choosing its colour and icon, and landing on it"><br>
      <b>Create a desktop</b> with ⌥⇧Space and go straight to it
    </td>
  </tr>
</table>

## Install

Requires **macOS 13 or later**, on Apple Silicon or Intel.

1. **[Download DeskNames.dmg](https://github.com/abrahamalfie41/DeskNames/releases/latest/download/DeskNames.dmg)**, open it, and drag **DeskNames** to **Applications**.
2. Open DeskNames. Its name and icon appear in the menu bar.
3. Allow it under **System Settings → Privacy & Security → Accessibility**. DeskNames needs this to press the desktop-switching shortcuts for you.

> **"Apple could not verify DeskNames"**: the app isn't notarized by Apple. Click **Done** (not *Move to Trash*), then go to **System Settings → Privacy & Security**, scroll down, and click **Open Anyway**. Only do this if you trust the download. [Apple's instructions](https://support.apple.com/en-us/102445).

If a jump doesn't work, open **System Settings → Keyboard → Keyboard Shortcuts → Mission Control** and make sure **Switch to Desktop N** has a key assigned. The shortcuts can stay switched off; DeskNames turns one on briefly when it needs it.

## Using it

| To… | Do this |
| --- | --- |
| Open the panel | Click DeskNames in the menu bar |
| Rename or restyle a desktop | Click its pencil in the panel |
| Search desktops | **⌥Space**, type, then Return |
| Cycle recent desktops | Hold **⌥**, press **Tab** (add Shift to go back), release **⌥** |
| Create a desktop | **⌥⇧Space** |
| Remove a desktop | Hold **⌥** in the panel, point at it and click **×** (or right-click it) |
| Change shortcuts, Open at Login, or the switch overlay | **⋯ → Settings** |

## How it works

macOS has no public API for desktops (Apple calls them *Spaces*), so DeskNames works with what macOS itself provides:

- **Jumping** uses macOS's built-in "Switch to Desktop N" keyboard shortcuts. DeskNames reads which key you've assigned, presses it once, and restores the shortcut's on/off setting afterwards. That gives a single native animation and needs no system modifications.
- **Reading the desktop list** uses private SkyLight functions, loaded at runtime so a macOS change shows an error instead of crashing the app.
- **Names are tied to each desktop's permanent ID**, not its position, so reordering desktops keeps the right names.
- **Apps per desktop** come from the public window list, plus a private SkyLight function that says which desktop each window is on. A window that's on every desktop belongs to an app set to **Assign To → All Desktops**. Windows are only read while the panel is open.
- **Adding and removing desktops** presses Mission Control's own **+** and **×** buttons through the Accessibility API. DeskNames re-checks the desktop list before acting and confirms the change afterwards.

More detail is in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Limitations

- Direct jumps work for regular desktops 1–16. Full-screen apps are listed but are reached through Mission Control.
- With several displays, keep the pointer on the display you want to switch.
- Private macOS APIs may change in a future macOS release.
- Full screen windows are not assigned to a desktop.

## Development

```bash
tools/run_tests.sh        # run the tests (or: swift test)
tools/build_app.sh        # build dist/DeskNames.app (universal)
dist/DeskNames.app/Contents/MacOS/DeskNames --diagnose   # print detected desktops
```

Every push runs the tests on GitHub Actions. Releases are built, tested, and packaged as a DMG by the **Package macOS release** workflow. See [CHANGELOG.md](CHANGELOG.md) for version history.

```text
Sources/DeskNames/
  App/        AppDelegate: menu bar item, windows, and wiring
  Spaces/     reading, switching, adding, and removing desktops
  Shortcuts/  global keyboard shortcuts
  Storage/    saved names and looks
  Models/     shared data types
  UI/         SwiftUI views and floating panels
  Support/    small helpers
Tests/DeskNamesTests/   Swift Testing suite
tools/                  build, test, and DMG packaging scripts
```

## License

[MIT](LICENSE)
