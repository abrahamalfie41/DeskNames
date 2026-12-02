import Foundation
import Testing
@testable import DeskNames

@Suite struct DesktopStoreTests {
    let defaults = makeDefaults()
    let style = DesktopAppearance(icon: "music.note", tint: "pink")

    @Test func defaultTitles() {
        let store = DesktopStore(defaults: defaults)
        #expect(store.title(for: makeDesktop(3)) == "Desktop 3")
        #expect(store.title(for: makeDesktop(9, fullscreen: true)) == "Full-screen app")
    }
    @Test func savesNamesAndLooksAcrossRestarts() {
        DesktopStore(defaults: defaults).save(key: "key-3", name: "  Music  ", appearance: style)
        let reopened = DesktopStore(defaults: defaults)
        #expect(reopened.title(for: makeDesktop(3)) == "Music")
        #expect(reopened.appearance(for: makeDesktop(3)) == style)
    }
    @Test func blankNameClearsTheCustomName() {
        let store = DesktopStore(defaults: defaults)
        store.save(key: "key-3", name: "Music", appearance: style)
        store.save(key: "key-3", name: "   ", appearance: style)
        #expect(store.title(for: makeDesktop(3)) == "Desktop 3")
        #expect(store.appearance(for: makeDesktop(3)) == style, "The look is still kept")
    }
    @Test func forgetRemovesEverything() {
        let store = DesktopStore(defaults: defaults)
        store.save(key: "key-3", name: "Music", appearance: style)
        store.forget(key: "key-3")
        let reopened = DesktopStore(defaults: defaults)
        #expect(reopened.names.isEmpty && reopened.appearances.isEmpty)
    }
    @Test func namesFollowTheDesktopNotItsPosition() {
        let store = DesktopStore(defaults: defaults)
        store.save(key: "uuid-A", name: "Work", appearance: style)
        let movedToPosition5 = Desktop(id: 42, key: "uuid-A", number: 5, fullscreen: false, shortcutNumber: 5)
        #expect(store.title(for: movedToPosition5) == "Work")
    }
}

@Suite struct LegacyDefaultsMigrationTests {
    @Test func copiesOldSettingsOnce() {
        let legacy = makeDefaults()
        let current = makeDefaults()
        legacy.set(["key-1": "Work"], forKey: "desktopNames")
        legacy.set(Data([1, 2, 3]), forKey: "searchShortcut")
        LegacyDefaultsMigration.run(from: legacy, to: current)
        #expect(current.dictionary(forKey: "desktopNames") as? [String: String] == ["key-1": "Work"])
        #expect(current.data(forKey: "searchShortcut") == Data([1, 2, 3]))

        legacy.set(["key-1": "Changed later"], forKey: "desktopNames")
        LegacyDefaultsMigration.run(from: legacy, to: current)
        #expect(current.dictionary(forKey: "desktopNames") as? [String: String] == ["key-1": "Work"], "Runs only once")
    }
    @Test func neverOverwritesNewerSettings() {
        let legacy = makeDefaults()
        let current = makeDefaults()
        legacy.set(["key-1": "Old"], forKey: "desktopNames")
        current.set(["key-1": "New"], forKey: "desktopNames")
        LegacyDefaultsMigration.run(from: legacy, to: current)
        #expect(current.dictionary(forKey: "desktopNames") as? [String: String] == ["key-1": "New"])
    }
}
