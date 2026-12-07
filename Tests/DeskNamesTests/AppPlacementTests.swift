import CoreGraphics
import Foundation
import Testing
@testable import DeskNames

// Which apps appear on which desktop row, and which go under "On all desktops".
@Suite struct AppPlacementTests {
    let names: [pid_t: String] = [1: "Firefox", 2: "Notes", 3: "WhatsApp", 4: "Terminal"]
    func window(_ id: CGWindowID, _ pid: pid_t, _ spaces: [UInt64]) -> WindowInfo {
        WindowInfo(windowID: id, pid: pid, spaces: spaces)
    }

    @Test func groupsAppsByDesktopInFrontToBackOrder() {
        let placement = AppPlacementRules.group([
            window(10, 2, [100]), window(11, 1, [100]), window(12, 4, [200])
        ], apps: names)
        #expect(placement.bySpace[100]?.map(\.name) == ["Notes", "Firefox"])
        #expect(placement.bySpace[200]?.map(\.name) == ["Terminal"])
        #expect(placement.onAllDesktops.isEmpty)
    }
    @Test func listsAnAppOncePerDesktop() {
        let placement = AppPlacementRules.group([
            window(10, 1, [100]), window(11, 1, [100]), window(12, 1, [200])
        ], apps: names)
        #expect(placement.bySpace[100]?.map(\.name) == ["Firefox"])
        #expect(placement.bySpace[200]?.map(\.name) == ["Firefox"], "One window on each desktop isn't 'all desktops'")
    }
    @Test func windowsOnSeveralDesktopsAreShared() {
        let placement = AppPlacementRules.group([
            window(10, 3, [100, 200, 300]), window(11, 1, [100])
        ], apps: names)
        #expect(placement.onAllDesktops.map(\.name) == ["WhatsApp"])
        #expect(placement.bySpace[100]?.map(\.name) == ["Firefox"], "Shared apps aren't repeated on every row")
    }
    @Test func sharedAppsAreNotAlsoListedOnADesktop() {
        let placement = AppPlacementRules.group([
            window(10, 3, [100]), window(11, 3, [100, 200])
        ], apps: names)
        #expect(placement.onAllDesktops.map(\.name) == ["WhatsApp"])
        #expect(placement.bySpace[100] == nil)
    }
    @Test func skipsMinimisedWindowsAndBackgroundApps() {
        let placement = AppPlacementRules.group([
            window(10, 2, []), window(11, 99, [100])
        ], apps: names)
        #expect(placement.bySpace.isEmpty && placement.onAllDesktops.isEmpty)
    }
}
