import AppKit
import SwiftUI

struct DesktopTint: Identifiable {
    let id: String
    let name: String
    let native: NSColor
    var color: Color { Color(nsColor: native) }
    static let all: [DesktopTint] = [
        .init(id: "blue", name: "Blue", native: .systemBlue),
        .init(id: "teal", name: "Teal", native: .systemTeal),
        .init(id: "green", name: "Green", native: .systemGreen),
        .init(id: "orange", name: "Orange", native: .systemOrange),
        .init(id: "pink", name: "Pink", native: .systemPink),
        .init(id: "purple", name: "Purple", native: .systemPurple),
        .init(id: "indigo", name: "Indigo", native: .systemIndigo),
        .init(id: "cyan", name: "Cyan", native: .systemCyan),
        .init(id: "mint", name: "Mint", native: .systemMint),
        .init(id: "red", name: "Red", native: .systemRed),
        .init(id: "brown", name: "Brown", native: .systemBrown),
        .init(id: "gray", name: "Graphite", native: .systemGray)
    ]
}

struct DesktopAppearance: Codable, Equatable {
    var icon: String
    var tint: String
    var palette: DesktopTint { DesktopTint.all.first { $0.id == tint } ?? DesktopTint.all[0] }
    static let icons: [(symbol: String, name: String)] = [
        ("display", "Desktop"), ("briefcase.fill", "Work"), ("house.fill", "Home"),
        ("chevron.left.forwardslash.chevron.right", "Code"), ("book.closed.fill", "Study"),
        ("paintpalette.fill", "Design"), ("bubble.left.and.bubble.right.fill", "Messages"),
        ("music.note", "Music"), ("safari.fill", "Browse"),
        ("gamecontroller.fill", "Games"), ("moon.fill", "Focus"), ("star.fill", "Favorite"),
        ("sum", "Summation"), ("function", "Function"), ("x.squareroot", "Square Root"),
        ("infinity", "Infinity"), ("divide", "Division"), ("plus.forwardslash.minus", "Plus / Minus"),
        ("equal", "Equality"), ("number", "Number Theory"), ("chart.xyaxis.line", "Graphs"),
        ("terminal.fill", "Terminal"), ("curlybraces", "Programming"), ("cpu", "Processor"),
        ("memorychip", "Memory"), ("network", "Networks"), ("externaldrive.fill", "Storage"),
        ("point.3.connected.trianglepath.dotted", "Algorithms"), ("lock.shield", "Security"),
        ("server.rack", "Servers")
    ]
    static func initial(key: String, title: String) -> DesktopAppearance {
        let checksum = key.utf8.reduce(0) { ($0 + Int($1)) % 997 }
        let title = title.lowercased()
        let symbol: String
        if title.contains("work") { symbol = "briefcase.fill" }
        else if title.contains("home") || title.contains("personal") { symbol = "house.fill" }
        else if title.contains("code") || title.contains("dev") { symbol = "chevron.left.forwardslash.chevron.right" }
        else if title.contains("study") || title.contains("read") { symbol = "book.closed.fill" }
        else if title.contains("design") { symbol = "paintpalette.fill" }
        else if title.contains("music") { symbol = "music.note" }
        else { symbol = "display" }
        return .init(icon: symbol, tint: DesktopTint.all[checksum % 6].id)
    }
}

struct DesktopPanelRow: Identifiable, Equatable {
    let id: UInt64
    let key: String
    let title: String
    let customName: String
    let subtitle: String
    let current: Bool
    let appearance: DesktopAppearance
    let switchable: Bool
    let removable: Bool
    /// Apps with windows on this desktop, most recently used first. Only filled in
    /// while the panel is open, since reading windows is extra work.
    var apps: [DesktopApp] = []
    var fullscreen: Bool = false
}

final class DesktopPanelState: ObservableObject {
    @Published var rows: [DesktopPanelRow] = []
    @Published var switching = false
    @Published var error: String?
    @Published var canAdd = true
    /// True while ⌥ is held with the panel open; the hovered desktop then shows a × button.
    @Published var optionHeld = false
    /// Apps set to appear on every desktop (Dock → Options → Assign To → All Desktops).
    @Published var sharedApps: [DesktopApp] = []
    @Published var shortcutLabel = "⌥Space"
    @Published var creationShortcutLabel = "⌥⇧Space"
}

