import Foundation

// Saves each desktop's custom name and look, keyed by the Space's permanent UUID
// so they survive reordering. Everything is kept in UserDefaults.
final class DesktopStore {
    static let maxNameLength = 80
    private enum Key {
        static let names = "desktopNames"
        static let appearances = "desktopAppearances"
    }
    private let defaults: UserDefaults
    private(set) var names: [String: String]
    private(set) var appearances: [String: DesktopAppearance]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        names = defaults.dictionary(forKey: Key.names) as? [String: String] ?? [:]
        if let data = defaults.data(forKey: Key.appearances),
           let saved = try? JSONDecoder().decode([String: DesktopAppearance].self, from: data) {
            appearances = saved
        } else {
            appearances = [:]
        }
    }

    static func normalizedName(_ name: String) -> String {
        String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxNameLength))
    }

    /// The custom name, or a default such as "Desktop 3".
    func title(for desktop: Desktop) -> String {
        names[desktop.key] ?? (desktop.fullscreen ? "Full-screen app" : "Desktop \(desktop.number)")
    }
    func customName(for key: String) -> String { names[key] ?? "" }
    func appearance(for desktop: Desktop) -> DesktopAppearance {
        appearances[desktop.key] ?? DesktopAppearance.initial(key: desktop.key, title: title(for: desktop))
    }

    /// Saves a name and look. A blank name clears the custom name.
    func save(key: String, name: String, appearance: DesktopAppearance) {
        let value = Self.normalizedName(name)
        names[key] = value.isEmpty ? nil : value
        appearances[key] = appearance
        persist()
    }
    /// Removes everything saved for a desktop that no longer exists.
    func forget(key: String) {
        names.removeValue(forKey: key)
        appearances.removeValue(forKey: key)
        persist()
    }
    private func persist() {
        defaults.set(names, forKey: Key.names)
        if let data = try? JSONEncoder().encode(appearances) {
            defaults.set(data, forKey: Key.appearances)
        }
    }
}

// The app's bundle ID changed from `local.desknames.app`. macOS keeps preferences per
// bundle ID, so copy the old ones across once so people keep their names and shortcuts.
enum LegacyDefaultsMigration {
    static let legacyDomain = "local.desknames.app"
    static let migratedKey = "migratedLegacyDefaults"
    static let keys = ["desktopNames", "desktopAppearances", "searchShortcut",
                       "createDesktopShortcut", "desktopSwitcherShortcut"]

    static func run(from legacy: UserDefaults? = UserDefaults(suiteName: legacyDomain),
                    to defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: migratedKey) else { return }
        defaults.set(true, forKey: migratedKey)
        guard let legacy else { return }
        for key in keys where defaults.object(forKey: key) == nil {
            if let value = legacy.object(forKey: key) { defaults.set(value, forKey: key) }
        }
    }
}
