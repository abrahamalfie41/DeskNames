import Foundation
@testable import DeskNames

func makeDesktop(_ id: UInt64, fullscreen: Bool = false, key: String? = nil) -> Desktop {
    Desktop(id: id, key: key ?? "key-\(id)", number: fullscreen ? 0 : Int(id),
            fullscreen: fullscreen, shortcutNumber: fullscreen ? nil : Int(id))
}

func makeRow(_ id: UInt64, _ name: String, _ number: Int, switchable: Bool = true, current: Bool? = nil) -> DesktopPanelRow {
    DesktopPanelRow(id: id, key: "key-\(id)", title: name, customName: name,
                    subtitle: "Desktop \(number)", current: current ?? (id == 1),
                    appearance: .initial(key: "key-\(id)", title: name),
                    switchable: switchable, removable: true)
}

/// A fresh, empty UserDefaults so tests never touch the real app's settings.
func makeDefaults() -> UserDefaults {
    let name = "DeskNamesTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
}
