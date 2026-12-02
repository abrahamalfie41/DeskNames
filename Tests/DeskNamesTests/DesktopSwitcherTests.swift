import Foundation
import Testing
@testable import DeskNames

// The ⌥Tab switcher: order of desktops and keyboard/mouse selection.
@Suite struct DesktopSwitcherTests {
    let rows = [makeRow(1, "Client Work", 1), makeRow(2, "Work", 2), makeRow(3, "Workshop", 3),
                makeRow(4, "Café & Notes", 4), makeRow(5, "Study", 5),
                makeRow(6, "Full-screen Work", 0, switchable: false)]
    let pointer = CGPoint(x: 100, y: 100)

    func ordered() -> [DesktopPanelRow] {
        var recency = DesktopRecency()
        for key in ["key-3", "key-2", "key-1", "key-1"] { recency.visit(key) }
        return recency.ordered(rows)
    }

    @Test func recencyRemovesDuplicates() {
        var recency = DesktopRecency()
        for key in ["key-3", "key-2", "key-1", "key-1"] { recency.visit(key) }
        #expect(recency.keys == ["key-1", "key-2", "key-3"])
    }
    @Test func currentFirstThenMostRecent() {
        #expect(ordered().map(\.id) == [1, 2, 3, 4, 5])
    }
    @Test func startsOnThePreviousDesktop() {
        #expect(DesktopSwitcherSession(rows: ordered(), reverse: false).selection == 1)
        #expect(DesktopSwitcherSession(rows: ordered(), reverse: true).selection == 4)
        #expect(DesktopSwitcherSession(rows: Array(ordered().dropFirst()), reverse: false).selection == 0,
                "From a full-screen app, the most recent desktop isn't skipped")
    }
    @Test func wrapsAround() {
        let switcher = DesktopSwitcherSession(rows: ordered(), reverse: false)
        switcher.move(-2, pointer: pointer)
        #expect(switcher.selection == 4)
        switcher.move(1, pointer: pointer)
        #expect(switcher.selection == 0)
    }
    @Test func mouseOnlySelectsAfterMoving() {
        let switcher = DesktopSwitcherSession(rows: ordered(), reverse: false)
        switcher.move(-1, pointer: pointer)
        switcher.hover(3, pointer: pointer)
        #expect(switcher.selection == 0)
        switcher.hover(3, pointer: CGPoint(x: 101, y: 100))
        #expect(switcher.selection == 3)
    }
    @Test func emptySwitcherIsSafe() {
        let empty = DesktopSwitcherSession(rows: [], reverse: false)
        empty.move(1, pointer: pointer)
        #expect(empty.selection == 0)
    }
}
