import AppKit
import Carbon

// Owns DeskNames' three global shortcuts (search, new desktop, desktop switcher):
// registering them at launch, recording new ones in Settings, and rejecting conflicts.
final class ShortcutCoordinator {
    private let states: [ShortcutAction: ShortcutSettingsState]
    private let registrars: [ShortcutAction: HotKeyRegistrar]
    private(set) var recording: ShortcutAction?
    private var recorder: Any?
    /// Recording only listens while the Settings window is the key window.
    var isSettingsWindowKey: () -> Bool = { false }
    /// Called whenever a saved shortcut changes, e.g. to update labels in the panel.
    var onChange: () -> Void = {}

    init(states: [ShortcutAction: ShortcutSettingsState], registrars: [ShortcutAction: HotKeyRegistrar]) {
        self.states = states
        self.registrars = registrars
    }

    func state(for action: ShortcutAction) -> ShortcutSettingsState { states[action]! }
    private func registrar(for action: ShortcutAction) -> HotKeyRegistrar { registrars[action]! }

    /// Registers every saved shortcut. Failures are shown as a message in Settings.
    func registerAll() {
        for action in ShortcutAction.allCases where registrar(for: action).register(state(for: action).shortcut) != noErr {
            state(for: action).message = "This shortcut is unavailable. Choose another combination."
        }
    }
    func unregisterAll() {
        stopRecording(restore: false)
        for action in ShortcutAction.allCases { registrar(for: action).unregister() }
    }

    /// The switcher also claims the Shift variant, which cycles backwards.
    static func bindings(for action: ShortcutAction, spec: ShortcutSpec) -> [ShortcutSpec] {
        action == .switcher ? [spec, spec.reversed] : [spec]
    }
    func conflicts(_ spec: ShortcutSpec, for action: ShortcutAction) -> Bool {
        let candidates = Self.bindings(for: action, spec: spec)
        return ShortcutAction.allCases.filter { $0 != action }.contains { other in
            Self.bindings(for: other, spec: state(for: other).shortcut).contains { existing in
                candidates.contains { $0.hasSameBinding(as: existing) }
            }
        }
    }

    // MARK: Recording
    func toggleRecording(for action: ShortcutAction) {
        if recording == action { stopRecording(restore: true); return }
        stopRecording(restore: true)
        let state = state(for: action)
        state.message = nil
        state.recording = true
        recording = action
        // Suspend all shortcuts so pressing another action's combination reaches the
        // recorder (and is rejected) instead of triggering that action.
        for registrar in registrars.values { registrar.unregister() }
        recorder = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.isSettingsWindowKey() else { return event }
            if event.keyCode == 53 && event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty {
                self.stopRecording(restore: true)
                return nil
            }
            guard let spec = ShortcutSpec.capture(event) else {
                state.message = "Include ⌘, ⌥, or ⌃ with a letter, number, or another key."
                return nil
            }
            self.apply(spec, for: action)
            return nil
        }
    }
    func stopRecording(restore: Bool) {
        if let recorder { NSEvent.removeMonitor(recorder); self.recorder = nil }
        guard let action = recording else { return }
        recording = nil
        state(for: action).recording = false
        restoreRegistrations(excluding: restore ? nil : action)
    }
    private func restoreRegistrations(excluding excluded: ShortcutAction?) {
        for action in ShortcutAction.allCases where action != excluded {
            let registrar = registrar(for: action)
            if !registrar.isRegistered && registrar.register(state(for: action).shortcut) != noErr {
                state(for: action).message = "Couldn’t restore this shortcut. Please choose another combination."
            }
        }
    }

    /// Saves and registers a new combination, unless it clashes or macOS refuses it.
    func apply(_ spec: ShortcutSpec, for action: ShortcutAction) {
        guard spec.valid else { return }
        let state = state(for: action)
        let registrar = registrar(for: action)
        guard !conflicts(spec, for: action) else {
            stopRecording(restore: true)
            state.message = "Each action needs a different shortcut. The switcher also reserves its Shift variant."
            return
        }
        if spec.hasSameBinding(as: state.shortcut) && !state.recording && registrar.isRegistered {
            state.message = nil
            return
        }
        if registrar.register(spec) == noErr {
            stopRecording(restore: false)
            state.save(spec)
            state.message = nil
            onChange()
        } else {
            stopRecording(restore: true)
            state.message = "That shortcut is unavailable or in use by another app. Try a different combination."
        }
    }
}
