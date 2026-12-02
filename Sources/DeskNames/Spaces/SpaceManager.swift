import AppKit
import ApplicationServices

// Pure rules for adding and removing desktops. They run both before opening
// Mission Control and again right before acting, in case anything changed meanwhile.
enum SpaceManagementPolicy {
    static let maxRegularDesktops = 16

    static func canRemove(_ target: UInt64, from desktops: [Desktop]) -> Bool {
        desktops.contains { $0.id == target && !$0.fullscreen }
            && desktops.filter { !$0.fullscreen }.count > 1
    }
    static func canAdd(to desktops: [Desktop]) -> Bool {
        desktops.filter { !$0.fullscreen }.count < maxRegularDesktops
    }
    /// The single desktop that appeared between two snapshots, or nil if the change is
    /// ambiguous (none, several, or something was also removed). Never guesses by position.
    static func createdDesktop(before: [Desktop], after: [Desktop]) -> Desktop? {
        let original = Set(before.map(\.id))
        let current = Set(after.map(\.id))
        let added = after.filter { !original.contains($0.id) }
        guard original.isSubset(of: current), added.count == 1, !added[0].fullscreen else { return nil }
        return added[0]
    }
    /// The nearest regular desktop to switch to before removing the active one.
    static func alternate(for target: UInt64, in desktops: [Desktop]) -> Desktop? {
        guard canRemove(target, from: desktops), let index = desktops.firstIndex(where: { $0.id == target }) else { return nil }
        return desktops.enumerated().filter { !$0.element.fullscreen && $0.element.id != target }
            .min { abs($0.offset - index) < abs($1.offset - index) }?.element
    }
}

// Adds and removes desktops by pressing Mission Control's own + and × buttons through
// the Accessibility API, so macOS itself moves windows safely. Mission Control is
// visible briefly. No Dock injection or SIP changes are needed.
final class SpaceManager {
    private let reader: SpacesReader
    private let missionControlURL = URL(fileURLWithPath: "/System/Applications/Mission Control.app")
    private var ownsMissionControl = false
    private var inProgress = false
    init(reader: SpacesReader) { self.reader = reader }

    func add(on snapshot: DesktopSnapshot, completion: @escaping (Desktop?, String?) -> Void) {
        perform(snapshot: snapshot, removing: nil) { [weak self] error in
            if let error { completion(nil, error); return }
            guard let latest = self?.reader.snapshot(forDisplay: snapshot.displayIdentifier),
                  let created = SpaceManagementPolicy.createdDesktop(before: snapshot.desktops, after: latest.desktops) else {
                completion(nil, "A desktop was added, but it couldn’t be identified safely. Check the desktop panel and customize it there before trying again.")
                return
            }
            completion(created, nil)
        }
    }
    func remove(_ target: UInt64, on snapshot: DesktopSnapshot, completion: @escaping (String?) -> Void) {
        guard SpaceManagementPolicy.canRemove(target, from: snapshot.desktops) else {
            completion("Keep at least one regular desktop on this display. Full-screen app Spaces are managed by their apps.")
            return
        }
        guard snapshot.active != target else {
            completion("Switch to another desktop before removing this one.")
            return
        }
        perform(snapshot: snapshot, removing: target, completion: completion)
    }

    // 1. Open Mission Control. 2. Wait for its controls to appear. 3. Re-check that the
    // desktop list is unchanged, then press + or ×. 4. Wait until the change is visible.
    private func perform(snapshot: DesktopSnapshot, removing target: UInt64?, completion: @escaping (String?) -> Void) {
        guard !inProgress else { completion("Another desktop change is still in progress."); return }
        guard AXIsProcessTrusted() else { completion("Enable Accessibility access for DeskNames first."); return }
        if target == nil && !SpaceManagementPolicy.canAdd(to: snapshot.desktops) {
            completion("This display already has the maximum of \(SpaceManagementPolicy.maxRegularDesktops) desktops."); return
        }
        inProgress = true
        ownsMissionControl = missionControl() == nil
        if ownsMissionControl && !NSWorkspace.shared.open(missionControlURL) {
            finish("Mission Control could not be opened.", completion: completion); return
        }
        Poll.repeatEvery(after: ownsMissionControl ? 0.45 : 0.15, attempts: 31, step: {
            guard let spaces = self.missionControlSpaces(for: snapshot) else { return false }
            if let error = self.pressControl(in: spaces, snapshot: snapshot, removing: target) {
                self.finish(error, completion: completion)
            } else {
                self.verify(snapshot: snapshot, removing: target, completion: completion)
            }
            return true
        }, timedOut: {
            self.finish("macOS did not expose the Mission Control desktop controls. Try again after closing Mission Control.", completion: completion)
        })
    }

    /// Mission Control's desktop strip for the snapshot's display, once it's on screen.
    private func missionControlSpaces(for snapshot: DesktopSnapshot) -> AXUIElement? {
        guard let group = missionControl(),
              let display = children(group).first(where: {
                  string($0, "AXIdentifier") == "mc.display"
                      && (attribute($0, "AXDisplayID") as? NSNumber)?.uint32Value == snapshot.displayID
              }) else { return nil }
        return children(display).first { string($0, "AXIdentifier") == "mc.spaces" }
    }

    /// Presses the + button, or the × of the target desktop. Returns an error message on failure.
    private func pressControl(in spaces: AXUIElement, snapshot: DesktopSnapshot, removing target: UInt64?) -> String? {
        guard let latest = reader.snapshot(forDisplay: snapshot.displayIdentifier),
              latest.desktops.map(\.id) == snapshot.desktops.map(\.id) else {
            return "The desktop order changed. Please try again."
        }
        let control: AXUIElement
        let action: CFString
        if let target {
            guard latest.active != target,
                  SpaceManagementPolicy.canRemove(target, from: latest.desktops),
                  let list = children(spaces).first(where: { string($0, "AXIdentifier") == "mc.spaces.list" }),
                  let index = latest.desktops.firstIndex(where: { $0.id == target }) else {
                return "This desktop can’t be removed right now. Switch to another desktop and try again."
            }
            let buttons = children(list)
            guard buttons.count == latest.desktops.count, buttons.indices.contains(index) else {
                return "The Mission Control desktop list changed. Please try again."
            }
            control = buttons[index]
            action = "AXRemoveDesktop" as CFString
        } else {
            guard let add = children(spaces).first(where: { string($0, "AXIdentifier") == "mc.spaces.add" }) else {
                return "macOS’s Add Desktop button is unavailable."
            }
            control = add
            action = kAXPressAction as CFString
        }
        guard AXUIElementPerformAction(control, action) == .success else {
            return "macOS didn’t accept the desktop change. Please try again."
        }
        return nil
    }

    private func verify(snapshot: DesktopSnapshot, removing target: UInt64?, completion: @escaping (String?) -> Void) {
        Poll.repeatEvery(attempts: 31, step: {
            guard let latest = self.reader.snapshot(forDisplay: snapshot.displayIdentifier) else { return false }
            let changed = target.map { id in !latest.desktops.contains { $0.id == id } }
                ?? latest.desktops.contains { desktop in !snapshot.desktops.contains { $0.id == desktop.id } }
            if changed { self.finish(nil, completion: completion) }
            return changed
        }, timedOut: {
            self.finish("The requested desktop change could not be verified. Check Mission Control before trying again.", completion: completion)
        })
    }
    private func finish(_ error: String?, completion: @escaping (String?) -> Void) {
        if ownsMissionControl && missionControl() != nil { _ = NSWorkspace.shared.open(missionControlURL) }
        ownsMissionControl = false
        inProgress = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { completion(error) }
    }

    // MARK: Accessibility helpers
    private func missionControl() -> AXUIElement? {
        guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else { return nil }
        let root = AXUIElementCreateApplication(dock.processIdentifier)
        AXUIElementSetMessagingTimeout(root, 0.25)
        return children(root).first { string($0, "AXIdentifier") == "mc" }
    }
    private func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }
    private func children(_ element: AXUIElement) -> [AXUIElement] { attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? [] }
    private func string(_ element: AXUIElement, _ name: String) -> String? { attribute(element, name) as? String }
}
