import Foundation
import Testing
@testable import DeskNames

@Suite struct SearchTests {
    let rows = [makeRow(1, "Client Work", 1), makeRow(2, "Work", 2), makeRow(3, "Workshop", 3),
                makeRow(4, "Café & Notes", 4), makeRow(5, "Study", 5),
                makeRow(6, "Full-screen Work", 0, switchable: false)]

    @Test func ranksExactThenPrefixThenSubstring() {
        #expect(DesktopSearch.results(rows, query: "work").map(\.id) == [2, 3, 1])
    }
    @Test func ignoresCaseAndSurroundingWhitespace() {
        #expect(DesktopSearch.results(rows, query: "  WORK ").map(\.id) == [2, 3, 1])
    }
    @Test func ignoresAccents() {
        #expect(DesktopSearch.results(rows, query: "cafe").map(\.id) == [4])
    }
    @Test func matchesSeveralWordsAcrossNameAndNumber() {
        #expect(DesktopSearch.results(rows, query: "client 1").map(\.id) == [1])
        #expect(DesktopSearch.results(rows, query: "5").map(\.id) == [5])
    }
    @Test func blankQueryListsOnlySwitchableDesktops() {
        #expect(DesktopSearch.results(rows, query: "").map(\.id) == [1, 2, 3, 4, 5])
        #expect(DesktopSearch.results(rows, query: "missing").isEmpty)
    }
    @Test func selectionStaysInBounds() {
        #expect(DesktopSearch.movedIndex(0, by: -1, count: 5) == 0)
        #expect(DesktopSearch.movedIndex(4, by: 1, count: 5) == 4)
        #expect(DesktopSearch.movedIndex(8, by: 0, count: 2) == 1)
        #expect(DesktopSearch.movedIndex(0, by: 1, count: 0) == 0)
    }
    @Test func typingResetsSelection() {
        let session = SearchSession()
        session.selection = 4
        session.query = "work"
        #expect(session.selection == 0)
    }
    @Test func keyboardBeatsAStationaryMouse() {
        let session = SearchSession()
        let pointer = CGPoint(x: 100, y: 100)
        session.navigate(by: 1, count: 5, pointer: pointer)
        session.hover(index: 4, pointer: pointer)
        #expect(session.selection == 1, "A stationary pointer can't override arrow keys")
        session.navigate(by: 1, count: 5, pointer: pointer)
        session.hover(index: 0, pointer: pointer)
        #expect(session.selection == 2, "Scrolling under the pointer keeps the keyboard selection")
        let moved = CGPoint(x: 101, y: 100)
        session.hover(index: 3, pointer: moved)
        #expect(session.selection == 3, "Moving the mouse selects again")
        session.navigate(by: -1, count: 5, pointer: moved)
        session.hover(index: 4, pointer: moved)
        #expect(session.selection == 2, "Arrow keys take priority again after mouse use")
    }
}
