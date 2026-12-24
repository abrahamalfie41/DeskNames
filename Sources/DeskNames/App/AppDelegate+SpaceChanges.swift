import AppKit
import ApplicationServices

// Removing a desktop. Adding one starts in NewDesktopView.swift.
extension AppDelegate {
    // Both the menu button and the global shortcut open the same creation form.
    func addDesktop() { openNewDesktopWindow() }

    /// `confirm` is false only for the panel's ⌥ × button: holding a key and clicking a
    /// button that appears just for this is already deliberate, and no windows are lost.
    func removeDesktop(_ id: UInt64, confirm: Bool = true) {
        guard !managingSpaces, !switching else { return }
        guard AXIsProcessTrusted() else { permissionHelp(); return }
        guard let snapshot = reader.snapshot(),
              let desktop = snapshot.desktops.first(where: { $0.id == id }),
              SpaceManagementPolicy.canRemove(id, from: snapshot.desktops) else {
            show("Keep one desktop", "The last regular desktop on a display cannot be removed. Full-screen app Spaces are managed by their apps.")
            return
        }
        popover.performClose(nil)
        hideSearch()
        NSApp.activate(ignoringOtherApps: true)
        if confirm {
            let alert = NSAlert()
            alert.messageText = "Remove “\(store.title(for: desktop))”?"
            alert.informativeText = "Its windows will move to another desktop. Your apps will stay open."
            alert.addButton(withTitle: "Remove Desktop")
            alert.addButton(withTitle: "Cancel")
            alert.buttons[0].contentTintColor = .systemRed
            guard alert.runModal() == .alertFirstButtonReturn else { return }
        }
        guard let latest = reader.snapshot(forDisplay: snapshot.displayIdentifier),
              SpaceManagementPolicy.canRemove(id, from: latest.desktops) else {
            show("Desktop changed", "The desktop list changed. Please try again."); return
        }
        managingSpaces = true
        refresh()
        if latest.active == id {
            guard let alternate = SpaceManagementPolicy.alternate(for: id, in: latest.desktops),
                  let number = alternate.shortcutNumber else {
                finishSpaceChange("Switch to another regular desktop before removing this one."); return
            }
            if let error = directSwitcher.jump(to: number) {
                finishSpaceChange(error); return
            }
            awaitRemovalDestination(id, key: desktop.key, display: snapshot.displayIdentifier)
        } else {
            spaceManager.remove(id, on: latest) { [weak self] error in
                self?.finishSpaceChange(error, removedKey: error == nil ? desktop.key : nil)
            }
        }
    }
    private func awaitRemovalDestination(_ id: UInt64, key: String, display: String) {
        Poll.repeatEvery(attempts: 36, step: {
            guard let snapshot = self.reader.snapshot(forDisplay: display),
                  SpaceManagementPolicy.canRemove(id, from: snapshot.desktops) else {
                self.finishSpaceChange("The desktop list changed. Please try again.")
                return true
            }
            guard snapshot.active != id else { return false }
            self.spaceManager.remove(id, on: snapshot) { [weak self] error in
                self?.finishSpaceChange(error, removedKey: error == nil ? key : nil)
            }
            return true
        }, timedOut: {
            self.finishSpaceChange("macOS couldn’t switch away from the desktop. Switch manually, then remove it again.")
        })
    }
    private func finishSpaceChange(_ error: String?, removedKey: String? = nil) {
        managingSpaces = false
        if let removedKey { store.forget(key: removedKey) }
        refresh()
        if let error { show("Desktop change wasn’t completed", error) }
        else if !popover.isShown { togglePanel() }
    }
}
