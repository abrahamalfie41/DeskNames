import AppKit
import SwiftUI

extension AppDelegate: NSWindowDelegate {
    // MARK: Search (⌥Space)
    func toggleSearch() {
        if searchWindow?.isVisible == true { hideSearch(); return }
        guard !switching, !managingSpaces, shortcuts.recording == nil else { return }
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        popover.performClose(nil)
        refresh()
        let session = SearchSession()
        searchSession = session
        let controller = NSHostingController(rootView: SearchPanelView(
            desktops: panelState, session: session,
            choose: { [weak self] id in self?.chooseSearchResult(id) }
        ))
        let panel = searchWindow ?? SearchPanel(contentRect: NSRect(x: 0, y: 0, width: 520, height: 450),
                                                styleMask: [.borderless], backing: .buffered, defer: false)
        panel.dismiss = nil
        panel.title = "Search Desktops"
        panel.isReleasedWhenClosed = false
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = true
        panel.level = .floating
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.contentViewController = controller
        controller.view.wantsLayer = true
        controller.view.layer?.cornerRadius = 18
        controller.view.layer?.masksToBounds = true
        panel.setContentSize(NSSize(width: 520, height: 450))
        if let visible = screen?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: visible.midX - 260, y: visible.midY - 150))
        } else { panel.center() }
        searchWindow = panel
        panel.dismiss = { [weak self] in self?.hideSearch() }
        if let searchKeyMonitor { NSEvent.removeMonitor(searchKeyMonitor) }
        searchKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self, weak panel] event in
            guard let self, panel?.isKeyWindow == true else { return event }
            if event.keyCode == 53 { self.hideSearch(); return nil }
            guard event.modifierFlags.intersection([.command, .control, .option]).isEmpty else { return event }
            let results = DesktopSearch.results(self.panelState.rows, query: session.query)
            switch event.keyCode {
            case 125:
                session.navigate(by: 1, count: results.count, pointer: NSEvent.mouseLocation)
                return nil
            case 126:
                session.navigate(by: -1, count: results.count, pointer: NSEvent.mouseLocation)
                return nil
            case 36, 76:
                if results.indices.contains(session.selection) { self.chooseSearchResult(results[session.selection].id) }
                return nil
            default: return event
            }
        }
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        updatePolling()
    }
    func hideSearch() {
        if let searchKeyMonitor { NSEvent.removeMonitor(searchKeyMonitor); self.searchKeyMonitor = nil }
        // Avoid a resignKey → orderOut → resignKey callback cycle.
        searchWindow?.dismiss = nil
        searchWindow?.orderOut(nil)
        searchSession = nil
        updatePolling()
    }
    func chooseSearchResult(_ id: UInt64) {
        hideSearch()
        switchDesktop(id)
    }

    // MARK: Settings and Help
    func openSettings() {
        popover.performClose(nil)
        hideSearch()
        loginItemSettings.refresh()
        if settingsWindow == nil {
            let controller = NSHostingController(rootView: ShortcutSettingsView(
                model: shortcuts.state(for: .search),
                creationModel: shortcuts.state(for: .createDesktop),
                switcherModel: shortcuts.state(for: .switcher),
                loginItem: loginItemSettings,
                hud: hudSettings,
                record: { [weak self] action in self?.shortcuts.toggleRecording(for: action) },
                restoreDefault: { [weak self] action in
                    guard let self else { return }
                    self.shortcuts.apply(self.shortcuts.state(for: action).defaultShortcut, for: action)
                }
            ))
            let window = NSWindow(contentViewController: controller)
            window.title = "DeskNames Settings"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.collectionBehavior = [.moveToActiveSpace]
            window.center()
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
    @objc func help() {
        popover.performClose(nil)
        hideSearch()
        if helpWindow == nil {
            let controller = NSHostingController(rootView: DeskNamesHelpView(
                shortcuts: shortcuts.state(for: .search),
                creationShortcuts: shortcuts.state(for: .createDesktop),
                switcherShortcuts: shortcuts.state(for: .switcher),
                openShortcutSettings: { [weak self] in self?.openSettings() }
            ))
            let window = NSWindow(contentViewController: controller)
            window.title = "DeskNames Help"
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            window.isReleasedWhenClosed = false
            window.collectionBehavior = [.moveToActiveSpace]
            window.setContentSize(NSSize(width: 480, height: 600))
            window.contentMinSize = NSSize(width: 440, height: 440)
            window.center()
            helpWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        helpWindow?.makeKeyAndOrderFront(nil)
    }

    // MARK: NSWindowDelegate
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        !(sender === newDesktopWindow && creationSession?.busy == true)
    }
    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        if window === newDesktopWindow { creationSession = nil }
        if window === settingsWindow { shortcuts.stopRecording(restore: true) }
    }
    func windowDidResignKey(_ notification: Notification) {
        if let window = notification.object as? NSWindow, window === settingsWindow {
            shortcuts.stopRecording(restore: true)
        }
    }
}
