import AppKit
import Darwin

// One macOS Space (a desktop or a full-screen app) as DeskNames sees it.
// `key` is the Space's permanent UUID, used to remember names across reordering.
// `shortcutNumber` is the "Switch to Desktop N" number; full-screen Spaces have none.
struct Desktop {
    let id: UInt64
    let key: String
    let number: Int
    let fullscreen: Bool
    let shortcutNumber: Int?
}

// The Spaces on one display at one moment.
struct DesktopSnapshot {
    let desktops: [Desktop]
    let active: UInt64
    let displayIdentifier: String
    let displayID: CGDirectDisplayID
}

// Read-only private APIs are loaded dynamically so an OS change fails gracefully.
final class SpacesReader {
    typealias Connection = @convention(c) () -> Int32
    typealias CopySpaces = @convention(c) (Int32) -> Unmanaged<CFArray>?
    typealias ActiveSpace = @convention(c) (Int32) -> UInt64
    typealias MenuDisplay = @convention(c) (Int32) -> Unmanaged<CFString>?
    let handle = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)
    func symbol<T>(_ name: String, _ type: T.Type) -> T? {
        guard let handle, let address = dlsym(handle, name) else { return nil }
        return unsafeBitCast(address, to: type)
    }
    func snapshot(forDisplay requestedDisplay: String? = nil) -> DesktopSnapshot? {
        guard let connection = symbol("CGSMainConnectionID", Connection.self),
              let copy = symbol("CGSCopyManagedDisplaySpaces", CopySpaces.self),
              let getActive = symbol("CGSGetActiveSpace", ActiveSpace.self),
              let raw = copy(connection())?.takeRetainedValue() as? [[String: Any]] else { return nil }
        let active = getActive(connection())
        let displayID = requestedDisplay ?? (symbol("CGSCopyActiveMenuBarDisplayIdentifier", MenuDisplay.self)?(connection())?.takeRetainedValue() as String?)
        if let requestedDisplay, !raw.contains(where: { ($0["Display Identifier"] as? String) == requestedDisplay }) { return nil }
        let display = raw.first { ($0["Display Identifier"] as? String) == displayID }
            ?? raw.first { (($0["Spaces"] as? [[String: Any]]) ?? []).contains { ($0["id64"] as? NSNumber)?.uint64Value == active } }
            ?? raw.first
        guard let display, let list = display["Spaces"] as? [[String: Any]], !list.isEmpty else { return nil }
        let current = (display["Current Space"] as? [String: Any])?["id64"] as? NSNumber
        let desktops = Self.decodeSpaces(list, allDisplays: raw)
        let identifier = display["Display Identifier"] as? String ?? "Main"
        let numericDisplay: CGDirectDisplayID
        if identifier == "Main" { numericDisplay = CGMainDisplayID() }
        else if let uuid = CFUUIDCreateFromString(kCFAllocatorDefault, identifier as CFString) {
            numericDisplay = CGDisplayGetDisplayIDFromUUID(uuid)
        } else { return nil }
        return DesktopSnapshot(desktops: desktops, active: current?.uint64Value ?? active,
                               displayIdentifier: identifier, displayID: numericDisplay)
    }
    // Mission Control numbers regular desktops across displays, excluding full-screen Spaces.
    static func decodeSpaces(_ list: [[String: Any]], allDisplays: [[String: Any]]) -> [Desktop] {
        var numbers: [UInt64: Int] = [:]
        var next = 1
        for display in allDisplays {
            for space in display["Spaces"] as? [[String: Any]] ?? [] {
                guard (space["type"] as? NSNumber)?.intValue == 0,
                      let id = (space["id64"] as? NSNumber)?.uint64Value else { continue }
                numbers[id] = next
                next += 1
            }
        }
        return list.compactMap { space in
            guard let id = (space["id64"] as? NSNumber)?.uint64Value else { return nil }
            let number = numbers[id]
            return Desktop(id: id, key: space["uuid"] as? String ?? "space-\(id)",
                           number: number ?? 0, fullscreen: number == nil, shortcutNumber: number)
        }
    }

}

