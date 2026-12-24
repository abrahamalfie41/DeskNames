import AppKit
import ApplicationServices
import SwiftUI

// The app's coordinator: owns the menu bar item and panel, keeps the desktop list
// fresh, and connects the UI to the pieces that do the real work:
//   SpacesReader          reads the list of desktops (Spaces/)
//   DirectDesktopSwitcher jumps to a desktop (Spaces/)
//   SpaceManager          adds and removes desktops (Spaces/)
//   DesktopStore          saves names and looks (Storage/)
//   ShortcutCoordinator   global keyboard shortcuts (Shortcuts/)
// Search, Settings, and Help windows live in AppDelegate+Windows.swift; adding and
// removing desktops in AppDelegate+SpaceChanges.swift and NewDesktopView.swift.
final class AppDelegate: NSObject, NSApplicationDelegate {
    let reader = SpacesReader()
    let store = DesktopStore()
    lazy var directSwitcher = DirectDesktopSwitcher(reader: reader)
    lazy var spaceManager = SpaceManager(reader: reader)
    lazy var windowsReader = WindowsReader(reader: reader)
    lazy var desktopSwitcher = DesktopSwitcherController(app: self)

    let searchHotKey = GlobalShortcut(identifier: 1)
    let creationHotKey = GlobalShortcut(identifier: 2)
    let switcherHotKey = GlobalShortcut(identifier: 3)
    lazy var shortcuts = ShortcutCoordinator(states: [
        .search: ShortcutSettingsState(preferenceKey: "searchShortcut", defaultShortcut: .standard),
        .createDesktop: ShortcutSettingsState(preferenceKey: "createDesktopShortcut", defaultShortcut: .createDesktop),
        .switcher: ShortcutSettingsState(preferenceKey: "desktopSwitcherShortcut", defaultShortcut: .desktopSwitcher)
    ], registrars: [.search: searchHotKey, .createDesktop: creationHotKey, .switcher: switcherHotKey])

    let loginItemSettings = LoginItemSettingsState()
    let hudSettings = SwitchHUDSettings()
    let hud = SwitchHUD()

    // Windows
    let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let popover = NSPopover()
    let panelState = DesktopPanelState()
    var newDesktopWindow: DesktopCreationPanel?
    var creationSession: DesktopCreationSession?
    var settingsWindow: NSWindow?
    var helpWindow: NSWindow?
    var searchWindow: SearchPanel?
    var searchSession: SearchSession?
    var searchKeyMonitor: Any?
    private var optionKeyMonitor: Any?

    // Current state
    var desktops: [Desktop] = []
    var active: UInt64 = 0
    var activeDisplay: String?
    var switching = false
    var managingSpaces = false
    var statusAppearance: DesktopAppearance?
    var didRequestAccessibility = false
    /// True while the panel is open, so window lists are only read when they're visible.
    var showsApps = false
    private var refreshTimer: Timer?
    /// A precaution: keeps macOS from putting DeskNames into App Nap, which can delay
    /// notifications and timers for apps without visible windows, so the HUD could show late.
    /// It doesn't stop the Mac from sleeping, and DeskNames stays idle between switches.
    private var noNapActivity: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        noNapActivity = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep,
            reason: "React to desktop switches immediately")
        status.button?.imagePosition = .imageLeading
        status.button?.font = .systemFont(ofSize: 12, weight: .medium)
        status.button?.target = self
        status.button?.action = #selector(togglePanel)
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        popover.contentViewController = NSHostingController(rootView: DesktopPanelView(
            model: panelState,
            select: { [weak self] id in self?.popover.performClose(nil); self?.switchDesktop(id) },
            save: { [weak self] key, name, appearance in self?.saveDesktop(key: key, name: name, appearance: appearance) },
            help: { [weak self] in self?.help() },
            permissions: { [weak self] in self?.accessibility() },
            search: { [weak self] in self?.toggleSearch() },
            settings: { [weak self] in self?.openSettings() },
            add: { [weak self] in self?.addDesktop() },
            remove: { [weak self] id in self?.removeDesktop(id) },
            removeNow: { [weak self] id in self?.removeDesktop(id, confirm: false) },
            quit: { [weak self] in self?.quit() }
        ))

        // Switching desktops posts a notification; screen changes can move the menu bar.
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(spacesMayHaveChanged),
                                                          name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(spacesMayHaveChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)

        searchHotKey.action = { [weak self] in self?.toggleSearch() }
        creationHotKey.action = { [weak self] in self?.addDesktop() }
        switcherHotKey.action = { [weak self] in self?.desktopSwitcher.invoke() }
        switcherHotKey.reverseAction = { [weak self] in self?.desktopSwitcher.invoke(reverse: true) }
        shortcuts.isSettingsWindowKey = { [weak self] in self?.settingsWindow?.isKeyWindow == true }
        shortcuts.onChange = { [weak self] in self?.updateShortcutLabels() }
        shortcuts.registerAll()
        updateShortcutLabels()

        refresh()
        updatePolling()
    }
    func applicationWillTerminate(_ notification: Notification) {
        desktopSwitcher.finish(commit: false)
        directSwitcher.restore()
        shortcuts.unregisterAll()
        if let searchKeyMonitor { NSEvent.removeMonitor(searchKeyMonitor) }
    }
    func updateShortcutLabels() {
        panelState.shortcutLabel = shortcuts.state(for: .search).shortcut.display
        panelState.creationShortcutLabel = shortcuts.state(for: .createDesktop).shortcut.display
    }

    // MARK: Keeping the desktop list fresh

    // macOS has no notification for desktops being added, removed, or reordered, so we
    // also poll: every second while a DeskNames window is open, otherwise every 5 seconds.
    var anyWindowVisible: Bool {
        popover.isShown || searchWindow?.isVisible == true || newDesktopWindow?.isVisible == true
    }
    func updatePolling() {
        let interval: TimeInterval = anyWindowVisible ? 1 : 5
        guard refreshTimer?.timeInterval != interval else { return }
        refreshTimer?.invalidate()
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in self?.refresh() }
        timer.tolerance = interval / 4
        // Common modes keep it running while a menu or alert is open, too.
        RunLoop.main.add(timer, forMode: .common)
        refreshTimer = timer
    }
    @objc func spacesMayHaveChanged(_ notification: Notification) {
        Log.spaces.debug("Notification: \(notification.name.rawValue, privacy: .public)")
        refresh()
    }

    func refresh() {
        panelState.switching = switching || managingSpaces
        guard let snapshot = reader.snapshot() else {
            status.button?.title = " DeskNames"
            status.button?.image = NSImage(systemSymbolName: "display", accessibilityDescription: "Desktops")
            panelState.error = "Your desktops aren’t available right now. Try reopening DeskNames."
            panelState.rows = []
            panelState.canAdd = false
            statusAppearance = nil
            return
        }
        let previousActive = active
        let previousDisplay = activeDisplay
        panelState.error = nil
        desktops = snapshot.desktops
        active = snapshot.active
        activeDisplay = snapshot.displayIdentifier
        let currentDesktop = desktops.first { $0.id == active }
        if let currentDesktop { desktopSwitcher.recency.visit(currentDesktop.key) }
        let current = currentDesktop.map(store.title) ?? "DeskNames"
        updateStatusItem(title: current, desktop: currentDesktop)

        if active != previousActive {
            let showHUD = SwitchHUDPolicy.shouldShow(previousActive: previousActive, previousDisplay: previousDisplay,
                                                     current: currentDesktop, display: snapshot.displayIdentifier,
                                                     enabled: hudSettings.enabled, busy: managingSpaces)
            Log.spaces.info("Active Space \(previousActive) → \(self.active) on \(snapshot.displayIdentifier, privacy: .public); HUD: \(showHUD)")
            if showHUD, let currentDesktop {
                hud.show(title: current, appearance: store.appearance(for: currentDesktop), on: snapshot.displayID)
            }
        }

        let placement = showsApps ? windowsReader.placement() : AppPlacement()
        let rows = desktops.map { desktop in
            let apps = placement.bySpace[desktop.id] ?? []
            // An unnamed full-screen Space is named after its app, e.g. "Keynote".
            let title = desktop.fullscreen && store.names[desktop.key] == nil
                ? (apps.first?.name ?? store.title(for: desktop)) : store.title(for: desktop)
            return DesktopPanelRow(id: desktop.id, key: desktop.key, title: title,
                                   customName: store.customName(for: desktop.key),
                                   subtitle: desktop.fullscreen ? "Full-screen app" : "Desktop \(desktop.number)",
                                   current: desktop.id == active, appearance: store.appearance(for: desktop),
                                   switchable: desktop.shortcutNumber.map { DirectDesktopSwitcher.hotKeyID(for: $0) != nil } ?? false,
                                   removable: SpaceManagementPolicy.canRemove(desktop.id, from: desktops),
                                   apps: apps, fullscreen: desktop.fullscreen)
        }
        if panelState.rows != rows { panelState.rows = rows }
        if panelState.sharedApps != placement.onAllDesktops { panelState.sharedApps = placement.onAllDesktops }
        panelState.canAdd = !managingSpaces && !switching && SpaceManagementPolicy.canAdd(to: desktops)
    }
    private func updateStatusItem(title: String, desktop: Desktop?) {
        status.button?.title = " " + (title.count > 28 ? String(title.prefix(27)) + "…" : title)
        status.button?.toolTip = title
        guard let desktop else { return }
        let style = store.appearance(for: desktop)
        guard statusAppearance != style else { return }
        let configuration = NSImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
            .applying(.init(paletteColors: [style.palette.native]))
        let image = NSImage(systemSymbolName: style.icon, accessibilityDescription: title)?
            .withSymbolConfiguration(configuration)
        image?.isTemplate = false
        status.button?.image = image
        statusAppearance = style
    }
    func saveDesktop(key: String, name: String, appearance: DesktopAppearance) {
        store.save(key: key, name: name, appearance: appearance)
        refresh()
    }

    // MARK: Menu bar panel
    @objc func togglePanel() {
        if popover.isShown { popover.performClose(nil); return }
        showsApps = true
        refresh()
        guard let button = status.button else { return }
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        watchOptionKey()
        updatePolling()
    }
    // Holding ⌥ reveals the × buttons, as in Mission Control. Only watched while the panel is open.
    private func watchOptionKey() {
        stopWatchingOptionKey()
        panelState.optionHeld = NSEvent.modifierFlags.contains(.option)
        optionKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            let held = event.modifierFlags.contains(.option)
            if let self, self.panelState.optionHeld != held { self.panelState.optionHeld = held }
            return event
        }
    }
    private func stopWatchingOptionKey() {
        if let optionKeyMonitor { NSEvent.removeMonitor(optionKeyMonitor) }
        optionKeyMonitor = nil
        panelState.optionHeld = false
    }

    // MARK: Switching
    func switchDesktop(_ target: UInt64) {
        guard !switching && !managingSpaces else { return }
        refresh()
        guard target != active, let desktop = desktops.first(where: { $0.id == target }) else { return }
        guard AXIsProcessTrusted() else { permissionHelp(); return }
        guard let number = desktop.shortcutNumber else {
            show("Full-screen Space", "Direct jumping currently supports regular desktops. Select this full-screen app through Mission Control.")
            return
        }
        switching = true
        panelState.switching = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            // Resolve again after the panel closes in case the desktop order changed.
            guard let latest = self.reader.snapshot(),
                  let destination = latest.desktops.first(where: { $0.id == target }),
                  destination.shortcutNumber == number else {
                self.failSwitch(); return
            }
            if let error = self.directSwitcher.jump(to: number) {
                self.finishSwitch()
                self.show("Direct desktop jump needs setup", error)
                return
            }
            // Wait up to ~4 seconds for macOS to finish the slide animation.
            Poll.repeatEvery(attempts: 36, step: {
                self.refresh()
                if self.active == target { self.finishSwitch() }
                return self.active == target
            }, timedOut: { self.failSwitch() })
        }
    }
    func finishSwitch() { switching = false; refresh() }
    func failSwitch() {
        finishSwitch()
        guard AXIsProcessTrusted() else { permissionHelp(); return }
        show("macOS didn’t complete the desktop switch", "Accessibility access is enabled for DeskNames. The shortcut was sent, but the expected desktop did not become active.\n\nCheck the target’s Switch to Desktop shortcut under System Settings → Keyboard → Keyboard Shortcuts → Mission Control. With multiple displays, keep the pointer on the display you want to switch.")
    }

    // MARK: Permissions and alerts
    static let accessibilitySettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
    @objc func accessibility() {
        popover.performClose(nil)
        if !didRequestAccessibility && !AXIsProcessTrusted() {
            didRequestAccessibility = true
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
        }
        NSWorkspace.shared.open(Self.accessibilitySettingsURL)
    }
    func permissionHelp() {
        popover.performClose(nil)
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "DeskNames needs Accessibility access"
        alert.informativeText = "Open System Settings → Privacy & Security → Accessibility and enable DeskNames. If it isn’t listed, click + and select the app.\n\nIf access is already enabled, quit and reopen DeskNames. If the issue continues, remove DeskNames from the list with the minus button, then add it again."
        alert.addButton(withTitle: "Open Settings")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.open(Self.accessibilitySettingsURL)
        }
    }
    func show(_ title: String, _ message: String) {
        popover.performClose(nil)
        hideSearch()
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert(); alert.messageText = title; alert.informativeText = message
        alert.addButton(withTitle: "OK"); alert.runModal()
    }
    @objc func quit() { NSApp.terminate(nil) }
}

extension AppDelegate: NSPopoverDelegate {
    func popoverDidClose(_ notification: Notification) {
        showsApps = false
        stopWatchingOptionKey()
        updatePolling()
    }
}
