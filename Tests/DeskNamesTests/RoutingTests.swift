import Foundation
import Testing
@testable import DeskNames

// How desktops are numbered and which macOS shortcut each jump uses.
@Suite struct RoutingTests {
    func space(_ id: UInt64, fullscreen: Bool = false) -> [String: Any] {
        ["id64": NSNumber(value: id), "uuid": "uuid-\(id)", "type": fullscreen ? 4 : 0]
    }

    @Test func numbersDesktopsAcrossDisplaysAndSkipsFullScreen() {
        let first = [space(10), space(99, fullscreen: true), space(20)]
        let second = [space(30), space(40), space(50)]
        let displays: [[String: Any]] = [["Spaces": first], ["Spaces": second]]
        let one = SpacesReader.decodeSpaces(first, allDisplays: displays)
        let two = SpacesReader.decodeSpaces(second, allDisplays: displays)
        #expect(one.map(\.shortcutNumber) == [1, nil, 2])
        #expect(one[1].fullscreen)
        #expect(two.map(\.shortcutNumber) == [3, 4, 5])
        #expect(two.last?.id == 50)
        #expect(two.last?.key == "uuid-50")
    }

    @Test func reorderingKeepsIdentity() {
        let reordered = [space(20), space(10)]
        let result = SpacesReader.decodeSpaces(reordered, allDisplays: [["Spaces": reordered]])
        #expect(result.first?.id == 20)
        #expect(result.first?.shortcutNumber == 1)
        #expect(result.last?.key == "uuid-10")
    }

    @Test func mapsDesktopNumbersToMacOSHotKeys() {
        #expect(DirectDesktopSwitcher.hotKeyID(for: 1) == 118)
        #expect(DirectDesktopSwitcher.hotKeyID(for: 5) == 122)
        #expect(DirectDesktopSwitcher.hotKeyID(for: 16) == 133)
        #expect(DirectDesktopSwitcher.hotKeyID(for: 0) == nil)
        #expect(DirectDesktopSwitcher.hotKeyID(for: 17) == nil)
    }
}
