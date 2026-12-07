# Architecture

DeskNames is a single AppKit + SwiftUI executable with no third-party dependencies. This page explains how the pieces fit together and why they were built this way.

## Overview

```text
                 ┌──────────────────────────────┐
  menu bar  ───▶ │ AppDelegate (App/)           │ ◀── global shortcuts (Shortcuts/)
  panel, search, │ keeps the desktop list fresh │
  switcher (UI/) │ and connects everything      │
                 └──┬─────────┬─────────┬───────┘
                    │         │         │
          SpacesReader  DirectDesktop  SpaceManager       DesktopStore
          (read list)   Switcher       (add/remove via    (names + looks,
                        (jump)         Mission Control)    UserDefaults)
```

| Piece | File | Job |
| --- | --- | --- |
| `SpacesReader` | `Spaces/SpacesReader.swift` | Reads the desktops on the active display and numbers them the same way Mission Control does. |
| `DirectDesktopSwitcher` | `Spaces/DirectDesktopSwitcher.swift` | Jumps to desktop *N* by sending macOS's own "Switch to Desktop N" shortcut. |
| `SpaceManager` + `SpaceManagementPolicy` | `Spaces/SpaceManager.swift` | Adds and removes desktops through Mission Control, plus the pure safety rules. |
| `WindowsReader` + `AppPlacementRules` | `Spaces/WindowsReader.swift` | Works out which apps have windows on which desktop. |
| `DesktopStore` | `Storage/DesktopStore.swift` | Saves names and looks, keyed by each desktop's UUID. |
| `ShortcutCoordinator` | `Shortcuts/ShortcutCoordinator.swift` | Registers, records, and validates the three global shortcuts. |
| `SwitchHUD` | `UI/SwitchHUD.swift` | The overlay shown after a switch. |
| `Poll` | `Support/Poll.swift` | The shared "check, wait, check again" loop used by the switch and Mission Control flows. |

## Key decisions

### Switching with macOS's own shortcuts
Other tools move between desktops by injecting code into the Dock, which needs System Integrity Protection turned off, or by pressing ⌃→ repeatedly, which animates through every desktop in between. DeskNames instead reads the key assigned to **Switch to Desktop N** (symbolic hotkeys 118–133) and posts that key once. If the user has that shortcut turned off, it's turned on for about 0.6 s and then restored. The restore runs exactly once, even if the app quits first.

### Private APIs, loaded defensively
Listing desktops needs private SkyLight functions (`CGSCopyManagedDisplaySpaces`, `CGSGetActiveSpace`, …). They're looked up with `dlsym` at runtime instead of linked, so if a macOS update removes one, DeskNames shows "Your desktops aren't available" instead of crashing at launch. `--diagnose` prints what the app can see.

### Identity over position
Each desktop has a permanent UUID. Names, looks, and recent-desktop history are all stored against that UUID, so dragging desktops around in Mission Control keeps every name in place. Desktop *numbers* are recalculated on every read and used only to pick the shortcut.

### Race-safe desktop changes
Adding or removing a desktop takes about a second of Mission Control UI, and the user can change things meanwhile. `SpaceManager` re-reads the desktop list right before pressing a button and aborts if the order changed. After creating a desktop, `SpaceManagementPolicy.createdDesktop` accepts the result only if **exactly one** new regular desktop appeared, so a name is never attached to the wrong desktop by guessing.

### Keeping the list fresh
macOS posts a notification when the active desktop changes, but not when desktops are added, removed, or reordered. DeskNames listens for the notification and also polls: every second while one of its windows is open, and every 5 seconds otherwise.

### Apps on each desktop
`CGWindowListCopyWindowInfo` lists every window with its owning app. No permission is needed for app names and icons, only for window titles. The private `CGSCopySpacesForWindows` then says which Space each window is on. A window reported on more than one Space is one the user assigned to **All Desktops**, so its app goes in the "On all desktops" section instead of on every row. Windows on no Space (minimised or hidden) and tiny helper windows are skipped, and so are apps without a Dock icon. This only runs while the panel is open, about once a second.

### Global shortcuts without extra permissions
Shortcuts use Carbon's `RegisterEventHotKey`, which doesn't need the Input Monitoring permission. The ⌥Tab switcher also registers ⌥⇧Tab for cycling backwards, and the Settings recorder rejects any combination that clashes with another action.

## Testing

Logic that doesn't need a live desktop session is kept in small pure types (`SpaceManagementPolicy`, `DesktopSearch`, `DesktopRecency`, `SwitchHUDPolicy`, `AppPlacementRules`, `Poll`) or takes its dependencies as parameters (`DesktopStore` and `ShortcutSettingsState` take a `UserDefaults`, `LoginItemSettingsState` takes a `LoginItemService`, `ShortcutCoordinator` takes `HotKeyRegistrar`s). The Swift Testing suite in `Tests/DeskNamesTests` covers these without changing any real desktops, shortcuts, or login items.

What still needs a manual check on a real Mac: actual jumps, Mission Control add/remove, global shortcut delivery, and how the windows look.

## Build and release

- `tools/build_app.sh [version] [build]` compiles a universal binary with `swiftc`, assembles the `.app` from `Resources/Info.plist`, and ad-hoc signs it. It calls `swiftc` directly so it also works on machines where the Command Line Tools' SwiftPM is broken.
- `tools/draw_icon.swift` draws `Resources/AppIcon.png` in code. The build turns that file into every icon size macOS needs.
- `tools/run_tests.sh` runs the same tests as `swift test` without SwiftPM.
- `.github/workflows/ci.yml` runs `swift build`, `swift test`, and the app build on every push and pull request.
- `.github/workflows/release.yml` (manual) tests, builds, packages the DMG with `tools/package_dmg.py`, and optionally publishes a GitHub release.

Because the app is ad-hoc signed rather than signed with a Developer ID, macOS treats each new build as a different app. Users must re-allow Accessibility after updating and use **Open Anyway** on first launch.
