import AppKit

// Use the target desktop's symbolic hotkey, not repeated left/right keystrokes.
// Private APIs are resolved at runtime and unavailability is reported to the user.
final class DirectDesktopSwitcher {
    typealias ReadKey = @convention(c) (UInt32, UnsafeMutablePointer<UInt16>?, UnsafeMutablePointer<UInt16>?, UnsafeMutablePointer<UInt32>?) -> Int32
    typealias IsEnabled = @convention(c) (UInt32) -> Bool
    typealias SetEnabled = @convention(c) (UInt32, Bool) -> Int32
    let reader: SpacesReader
    var restorePending: (() -> Void)?
    init(reader: SpacesReader) { self.reader = reader }

    static func hotKeyID(for number: Int) -> UInt32? {
        guard (1...16).contains(number) else { return nil }
        return UInt32(117 + number)
    }
    func restore() { restorePending?(); restorePending = nil }

    // Returns a setup explanation on failure. A successful call sends exactly one key pair.
    func jump(to number: Int) -> String? {
        restore()
        guard let hotKey = Self.hotKeyID(for: number),
              let read = reader.symbol("CGSGetSymbolicHotKeyValue", ReadKey.self),
              let enabled = reader.symbol("CGSIsSymbolicHotKeyEnabled", IsEnabled.self),
              let setEnabled = reader.symbol("CGSSetSymbolicHotKeyEnabled", SetEnabled.self) else {
            return "macOS’s direct desktop command is unavailable. Direct jumps support regular desktops 1–16."
        }
        var character: UInt16 = 0xffff
        var key: UInt16 = 0xffff
        var modifiers: UInt32 = 0
        guard read(hotKey, &character, &key, &modifiers) == 0,
              key != 0xffff, !(key == 0 && character == 0xffff), key < 128 else {
            return "Assign a shortcut to Switch to Desktop \(number) in System Settings → Keyboard → Keyboard Shortcuts → Mission Control, then try again."
        }
        guard let source = CGEventSource(stateID: .hidSystemState),
              let down = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: false) else {
            return "macOS could not create the direct desktop shortcut."
        }
        let wasEnabled = enabled(hotKey)
        if !wasEnabled {
            guard setEnabled(hotKey, true) == 0 else {
                return "Enable Switch to Desktop \(number) in Keyboard → Keyboard Shortcuts → Mission Control."
            }
            // Every lease is restored once, including on app quit. Old timers cannot
            // disable the hotkey belonging to a later jump.
            var restored = false
            let cleanup = {
                guard !restored else { return }
                restored = true
                _ = setEnabled(hotKey, false)
            }
            restorePending = cleanup
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: cleanup)
        }
        down.flags = CGEventFlags(rawValue: UInt64(modifiers))
        // Number keys do not have the arrow-specific Fn flag.
        up.flags = []
        down.post(tap: .cghidEventTap)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) { up.post(tap: .cghidEventTap) }
        return nil
    }
}

