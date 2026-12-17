import Carbon
import Foundation
import Testing
@testable import DeskNames

final class FakeRegistrar: HotKeyRegistrar {
    var registered: ShortcutSpec?
    var refuse: Set<UInt32> = []   // key codes macOS "refuses"
    var isRegistered: Bool { registered != nil }
    func register(_ spec: ShortcutSpec) -> OSStatus {
        if refuse.contains(spec.keyCode) { return OSStatus(eventHotKeyExistsErr) }
        registered = spec
        return noErr
    }
    func unregister() { registered = nil }
}

@Suite struct ShortcutSpecTests {
    @Test func defaults() {
        #expect(ShortcutSpec.standard.valid && ShortcutSpec.standard.display == "⌥Space")
        #expect(ShortcutSpec.createDesktop.valid && ShortcutSpec.createDesktop.display == "⌥⇧Space")
        #expect(ShortcutSpec.desktopSwitcher.display == "⌥Tab")
        #expect(!ShortcutSpec.createDesktop.hasSameBinding(as: .standard))
    }
    @Test func switcherReservesItsShiftVariant() {
        #expect(ShortcutSpec.desktopSwitcher.reversed.display == "⌥⇧Tab")
        #expect(ShortcutSpec.desktopSwitcher.reversed.reversed == .desktopSwitcher)
    }
    @Test func validation() {
        let custom = ShortcutSpec(keyCode: 40, modifiers: UInt32(controlKey | optionKey), keyLabel: "K")
        #expect(custom.valid && custom.display == "⌃⌥K")
        #expect(!ShortcutSpec(keyCode: 40, modifiers: UInt32(shiftKey), keyLabel: "K").valid, "Shift alone would block typing")
        #expect(!ShortcutSpec(keyCode: 55, modifiers: UInt32(cmdKey), keyLabel: "Command").valid, "Modifier-only")
    }
    @Test func conflictsCompareKeysNotLabels() {
        let sameKeys = ShortcutSpec(keyCode: ShortcutSpec.createDesktop.keyCode,
                                    modifiers: ShortcutSpec.createDesktop.modifiers, keyLabel: ")")
        #expect(sameKeys.hasSameBinding(as: .createDesktop))
    }
    @Test func savedShortcutSurvivesRestart() {
        let defaults = makeDefaults()
        let custom = ShortcutSpec(keyCode: 40, modifiers: UInt32(controlKey | optionKey), keyLabel: "K")
        ShortcutSettingsState(preferenceKey: "searchShortcut", defaults: defaults).save(custom)
        #expect(ShortcutSettingsState(preferenceKey: "searchShortcut", defaults: defaults).shortcut == custom)
        #expect(ShortcutSettingsState(preferenceKey: "other", defaultShortcut: .createDesktop, defaults: defaults).shortcut == .createDesktop)
    }
}

@Suite struct ShortcutCoordinatorTests {
    let defaults = makeDefaults()
    let registrars: [ShortcutAction: FakeRegistrar] = [.search: FakeRegistrar(), .createDesktop: FakeRegistrar(), .switcher: FakeRegistrar()]

    func makeCoordinator() -> ShortcutCoordinator {
        ShortcutCoordinator(states: [
            .search: ShortcutSettingsState(preferenceKey: "s", defaultShortcut: .standard, defaults: defaults),
            .createDesktop: ShortcutSettingsState(preferenceKey: "c", defaultShortcut: .createDesktop, defaults: defaults),
            .switcher: ShortcutSettingsState(preferenceKey: "w", defaultShortcut: .desktopSwitcher, defaults: defaults)
        ], registrars: registrars)
    }

    @Test func registersEverythingAtLaunch() {
        let coordinator = makeCoordinator()
        coordinator.registerAll()
        #expect(registrars[.search]?.registered == .standard)
        #expect(registrars[.switcher]?.registered == .desktopSwitcher)
    }
    @Test func rejectsAShortcutAlreadyUsedByAnotherAction() {
        let coordinator = makeCoordinator()
        coordinator.registerAll()
        coordinator.apply(.standard, for: .createDesktop)
        #expect(coordinator.state(for: .createDesktop).shortcut == .createDesktop)
        #expect(coordinator.state(for: .createDesktop).message != nil)
    }
    @Test func rejectsTheSwitchersReverseVariant() {
        let coordinator = makeCoordinator()
        coordinator.registerAll()
        coordinator.apply(ShortcutSpec.desktopSwitcher.reversed, for: .search)
        #expect(coordinator.state(for: .search).shortcut == .standard)
    }
    @Test func savesAndRegistersANewShortcut() {
        let coordinator = makeCoordinator()
        var changes = 0
        coordinator.onChange = { changes += 1 }
        coordinator.registerAll()
        let custom = ShortcutSpec(keyCode: 40, modifiers: UInt32(controlKey | optionKey), keyLabel: "K")
        coordinator.apply(custom, for: .search)
        #expect(coordinator.state(for: .search).shortcut == custom)
        #expect(registrars[.search]?.registered == custom)
        #expect(changes == 1)
        #expect(ShortcutSettingsState(preferenceKey: "s", defaults: defaults).shortcut == custom)
    }
    @Test func keepsTheOldShortcutWhenMacOSRefuses() {
        let coordinator = makeCoordinator()
        coordinator.registerAll()
        registrars[.search]?.refuse = [40]
        coordinator.apply(ShortcutSpec(keyCode: 40, modifiers: UInt32(cmdKey), keyLabel: "K"), for: .search)
        #expect(coordinator.state(for: .search).shortcut == .standard)
        #expect(registrars[.search]?.registered == .standard)
        #expect(coordinator.state(for: .search).message != nil)
    }
}
