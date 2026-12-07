import AppKit

// An app with at least one window on a desktop. Equatable by value so panel rows
// only redraw when the set of apps actually changes.
struct DesktopApp: Identifiable, Equatable {
    let pid: pid_t
    let name: String
    var id: pid_t { pid }
}

// Which apps have windows on which desktop, plus apps set to "All Desktops".
struct AppPlacement: Equatable {
    var bySpace: [UInt64: [DesktopApp]] = [:]
    var onAllDesktops: [DesktopApp] = []
}

// One window as reported by macOS: its owner and the Spaces it's on.
struct WindowInfo {
    let windowID: CGWindowID
    let pid: pid_t
    let spaces: [UInt64]
}

// Pure grouping rules, kept separate so they can be tested without real windows.
enum AppPlacementRules {
    /// Groups windows into apps per desktop. `windows` must be in front-to-back order,
    /// so each list starts with the most recently used app.
    /// - A window on more than one Space is on all desktops ("Assign To: All Desktops").
    /// - A window on no Space (e.g. minimised or hidden) isn't shown anywhere.
    /// - An app with any all-desktops window is listed only under "On all desktops".
    static func group(_ windows: [WindowInfo], apps: [pid_t: String]) -> AppPlacement {
        let sharedPIDs = Set(windows.filter { $0.spaces.count > 1 }.map(\.pid))
        var placement = AppPlacement()
        var seenShared = Set<pid_t>()
        var seenPerSpace: [UInt64: Set<pid_t>] = [:]
        for window in windows {
            guard let name = apps[window.pid], !window.spaces.isEmpty else { continue }
            let app = DesktopApp(pid: window.pid, name: name)
            if sharedPIDs.contains(window.pid) {
                if seenShared.insert(window.pid).inserted { placement.onAllDesktops.append(app) }
                continue
            }
            let space = window.spaces[0]
            if seenPerSpace[space, default: []].insert(window.pid).inserted {
                placement.bySpace[space, default: []].append(app)
            }
        }
        return placement
    }
}

// Reads the window list (public CoreGraphics API, no permission needed for app names)
// and asks a private SkyLight function which Space each window is on.
final class WindowsReader {
    typealias SpacesForWindows = @convention(c) (Int32, Int32, CFArray) -> Unmanaged<CFArray>?
    private let reader: SpacesReader
    private let ownPID = ProcessInfo.processInfo.processIdentifier
    init(reader: SpacesReader) { self.reader = reader }

    func windows() -> [WindowInfo] {
        guard let connection = reader.symbol("CGSMainConnectionID", SpacesReader.Connection.self),
              let spacesFor = reader.symbol("CGSCopySpacesForWindows", SpacesForWindows.self),
              let list = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return [] }
        let cid = connection()
        return list.compactMap { info -> WindowInfo? in
            // Normal app windows only: layer 0, visible, and not tiny helper windows.
            guard (info[kCGWindowLayer as String] as? Int) == 0,
                  let id = info[kCGWindowNumber as String] as? CGWindowID,
                  let pid = info[kCGWindowOwnerPID as String] as? pid_t, pid != ownPID,
                  (info[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                  let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict),
                  bounds.width >= 50, bounds.height >= 50 else { return nil }
            // Mask 7 asks for every kind of Space the window is on.
            let spaces = (spacesFor(cid, 7, [NSNumber(value: id)] as CFArray)?.takeRetainedValue() as? [NSNumber])?
                .map(\.uint64Value) ?? []
            return WindowInfo(windowID: id, pid: pid, spaces: spaces)
        }
    }

    /// Regular apps only (those with a Dock icon), so background helpers stay hidden.
    func placement() -> AppPlacement {
        let windows = windows()
        var names: [pid_t: String] = [:]
        for pid in Set(windows.map(\.pid)) {
            guard let app = NSRunningApplication(processIdentifier: pid),
                  app.activationPolicy == .regular else { continue }
            names[pid] = app.localizedName ?? app.bundleIdentifier ?? "App"
        }
        return AppPlacementRules.group(windows, apps: names)
    }
}
