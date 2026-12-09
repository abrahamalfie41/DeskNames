import AppKit
import SwiftUI

// The on/off switch for the HUD, saved in UserDefaults. On by default.
final class SwitchHUDSettings: ObservableObject {
    static let preferenceKey = "showSwitchHUD"
    private let defaults: UserDefaults
    @Published var enabled: Bool { didSet { defaults.set(enabled, forKey: Self.preferenceKey) } }
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        enabled = defaults.object(forKey: Self.preferenceKey) as? Bool ?? true
    }
}

// Decides when the HUD should appear. Kept separate from the window so it can be tested.
enum SwitchHUDPolicy {
    /// Show the HUD when the active desktop changes on the same display. Skip the first
    /// reading at launch, moves between displays, full-screen apps, and DeskNames' own
    /// add/remove flows (where Mission Control is already on screen).
    static func shouldShow(previousActive: UInt64, previousDisplay: String?,
                           current: Desktop?, display: String,
                           enabled: Bool, busy: Bool) -> Bool {
        guard enabled, !busy, previousActive != 0, previousDisplay == display,
              let current, current.id != previousActive, !current.fullscreen else { return false }
        return true
    }
}

struct SwitchHUDView: View {
    let title: String
    let appearance: DesktopAppearance
    var body: some View {
        VStack(spacing: 12) {
            DesktopBadge(appearance: appearance, size: 64)
            Text(title)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .lineLimit(1)
        }
        .padding(.horizontal, 28).padding(.vertical, 22)
        .frame(minWidth: 180, maxWidth: 360)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22))
    }
}

// A small, click-through overlay that shows the desktop's icon and name for about a
// second after a switch. It never takes focus and appears above full-screen apps.
final class SwitchHUD {
    private var panel: NSPanel?
    private var generation = 0
    var visibleDuration: TimeInterval = 0.9

    func show(title: String, appearance: DesktopAppearance, on displayID: CGDirectDisplayID) {
        // Use a new window for every switch. A single long-lived window stopped being shown
        // on the active desktop after DeskNames had run for days (macOS reported it as off
        // screen even though it was ordered front), so the overlay silently disappeared.
        // A fresh window also means an older one's fade-out can't hide this one.
        self.panel?.orderOut(nil)
        let panel = makePanel()
        self.panel = panel
        let host = NSHostingView(rootView: SwitchHUDView(title: title, appearance: appearance))
        panel.contentView = host
        let size = host.fittingSize
        let screen = NSScreen.screens.first {
            ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == displayID
        } ?? NSScreen.main
        let frame = screen?.frame ?? .zero
        panel.setFrame(NSRect(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2,
                              width: size.width, height: size.height), display: true)
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        Log.hud.debug("Shown on display \(displayID) at \(Int(panel.frame.minX)),\(Int(panel.frame.minY)) size \(Int(size.width))×\(Int(size.height))")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak panel] in
            guard let panel else { return }
            Log.hud.debug("After 0.2 s: on active desktop \(panel.isOnActiveSpace), visible \(panel.occlusionState.contains(.visible))")
        }
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                             userInfo: [.announcement: title, .priority: NSAccessibilityPriorityLevel.medium.rawValue])

        // A newer show() cancels the fade of an older one.
        generation += 1
        let current = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + visibleDuration) { [weak self] in
            guard let self, self.generation == current else { return }
            if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                panel.orderOut(nil); return
            }
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.25
                panel.animator().alphaValue = 0
            }, completionHandler: { [weak self] in
                if self?.generation == current { panel.orderOut(nil) }
            })
        }
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.level = .statusBar
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        return panel
    }
}
