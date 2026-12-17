import AppKit
import Carbon
import SwiftUI

struct ShortcutSpec: Codable, Equatable {
    let keyCode: UInt32
    let modifiers: UInt32
    let keyLabel: String
    static let standard = ShortcutSpec(keyCode: 49, modifiers: UInt32(optionKey), keyLabel: "Space")
    static let createDesktop = ShortcutSpec(keyCode: 49, modifiers: UInt32(optionKey | shiftKey), keyLabel: "Space")
    static let desktopSwitcher = ShortcutSpec(keyCode: 48, modifiers: UInt32(optionKey), keyLabel: "Tab")
    var reversed: ShortcutSpec { ShortcutSpec(keyCode: keyCode, modifiers: modifiers ^ UInt32(shiftKey), keyLabel: keyLabel) }
    func hasSameBinding(as other: ShortcutSpec) -> Bool { keyCode == other.keyCode && modifiers == other.modifiers }
    var valid: Bool {
        let allowed = UInt32(cmdKey | controlKey | optionKey | shiftKey)
        return keyCode < 128 && ![54, 55, 56, 57, 58, 59, 60, 61, 62, 63].contains(keyCode)
            && modifiers & UInt32(cmdKey | controlKey | optionKey) != 0
            && modifiers & ~allowed == 0 && !keyLabel.isEmpty
    }
    var display: String {
        [(UInt32(controlKey), "⌃"), (UInt32(optionKey), "⌥"), (UInt32(shiftKey), "⇧"), (UInt32(cmdKey), "⌘")]
            .filter { modifiers & $0.0 != 0 }.map(\.1).joined() + keyLabel
    }
    static func capture(_ event: NSEvent) -> ShortcutSpec? {
        var modifiers: UInt32 = 0
        if event.modifierFlags.contains(.command) { modifiers |= UInt32(cmdKey) }
        if event.modifierFlags.contains(.control) { modifiers |= UInt32(controlKey) }
        if event.modifierFlags.contains(.option) { modifiers |= UInt32(optionKey) }
        if event.modifierFlags.contains(.shift) { modifiers |= UInt32(shiftKey) }
        let labels: [UInt16: String] = [36: "Return", 48: "Tab", 49: "Space", 51: "Delete", 53: "Escape", 123: "←", 124: "→", 125: "↓", 126: "↑", 122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12"]
        let label = labels[event.keyCode] ?? event.characters(byApplyingModifiers: [])?.uppercased() ?? event.charactersIgnoringModifiers?.uppercased() ?? ""
        let spec = ShortcutSpec(keyCode: UInt32(event.keyCode), modifiers: modifiers, keyLabel: label)
        return spec.valid ? spec : nil
    }
}

final class GlobalShortcut {
    private var keyRef: EventHotKeyRef?
    private var reverseKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    var action: (() -> Void)?
    var reverseAction: (() -> Void)?
    private let signature: OSType = 0x444e414d // DNAM
    private let identifier: UInt32
    init(identifier: UInt32 = 1) {
        self.identifier = identifier
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            let owner = Unmanaged<GlobalShortcut>.fromOpaque(context).takeUnretainedValue()
            var id = EventHotKeyID()
            let error = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            guard error == noErr, id.signature == owner.signature, (id.id == owner.identifier || id.id == owner.identifier + 100) else { return OSStatus(eventNotHandledErr) }
            let reverse = id.id == owner.identifier + 100
            DispatchQueue.main.async { [weak owner] in
                if reverse { owner?.reverseAction?() } else { owner?.action?() }
            }
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handlerRef)
    }
    func register(_ spec: ShortcutSpec) -> OSStatus {
        guard spec.valid, handlerRef != nil else { return OSStatus(paramErr) }
        var replacement: EventHotKeyRef?
        let error = RegisterEventHotKey(spec.keyCode, spec.modifiers, EventHotKeyID(signature: signature, id: identifier), GetApplicationEventTarget(), 0, &replacement)
        guard error == noErr else { return error }
        var reverseReplacement: EventHotKeyRef?
        if reverseAction != nil {
            let reverseError = RegisterEventHotKey(spec.reversed.keyCode, spec.reversed.modifiers,
                EventHotKeyID(signature: signature, id: identifier + 100), GetApplicationEventTarget(), 0, &reverseReplacement)
            guard reverseError == noErr else {
                if let replacement { UnregisterEventHotKey(replacement) }
                return reverseError
            }
        }
        unregister()
        keyRef = replacement
        reverseKeyRef = reverseReplacement
        return noErr
    }
    var isRegistered: Bool { keyRef != nil }
    func unregister() { if let keyRef { UnregisterEventHotKey(keyRef) }; keyRef = nil; if let reverseKeyRef { UnregisterEventHotKey(reverseKeyRef) }; reverseKeyRef = nil }
    deinit { unregister(); if let handlerRef { RemoveEventHandler(handlerRef) } }
}

// Lets the shortcut coordinator be tested with fake registrations.
protocol HotKeyRegistrar: AnyObject {
    var isRegistered: Bool { get }
    func register(_ spec: ShortcutSpec) -> OSStatus
    func unregister()
}
extension GlobalShortcut: HotKeyRegistrar {}

enum ShortcutAction: CaseIterable { case search, createDesktop, switcher }

// One shortcut's saved combination plus the state the Settings row shows.
final class ShortcutSettingsState: ObservableObject {
    @Published var shortcut: ShortcutSpec
    @Published var recording = false
    @Published var message: String?
    let defaultShortcut: ShortcutSpec
    private let preferenceKey: String
    private let defaults: UserDefaults
    init(preferenceKey: String = "searchShortcut", defaultShortcut: ShortcutSpec = .standard, defaults: UserDefaults = .standard) {
        self.preferenceKey = preferenceKey
        self.defaultShortcut = defaultShortcut
        self.defaults = defaults
        if let data = defaults.data(forKey: preferenceKey),
           let saved = try? JSONDecoder().decode(ShortcutSpec.self, from: data), saved.valid {
            shortcut = saved
        } else { shortcut = defaultShortcut }
    }
    func save(_ spec: ShortcutSpec) {
        shortcut = spec
        if let data = try? JSONEncoder().encode(spec) { defaults.set(data, forKey: preferenceKey) }
    }
}
