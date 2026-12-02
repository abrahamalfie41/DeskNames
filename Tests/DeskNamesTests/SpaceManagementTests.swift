import Foundation
import Testing
@testable import DeskNames

@Suite struct RemovalRuleTests {
    let only = [makeDesktop(1), makeDesktop(9, fullscreen: true)]
    let several = [makeDesktop(1), makeDesktop(9, fullscreen: true), makeDesktop(2), makeDesktop(3)]

    @Test func protectsTheLastDesktopAndFullScreenApps() {
        #expect(!SpaceManagementPolicy.canRemove(1, from: only))
        #expect(!SpaceManagementPolicy.canRemove(9, from: several))
        #expect(!SpaceManagementPolicy.canRemove(77, from: several), "Unknown desktop")
        #expect(SpaceManagementPolicy.canRemove(2, from: several))
    }
    @Test func switchesToTheNearestRegularDesktopFirst() {
        #expect(SpaceManagementPolicy.alternate(for: 2, in: several)?.id == 3)
        #expect(SpaceManagementPolicy.alternate(for: 1, in: only) == nil)
    }
    @Test func limitsToSixteenDesktops() {
        let sixteen = (1...16).map { makeDesktop(UInt64($0)) }
        #expect(!SpaceManagementPolicy.canAdd(to: sixteen))
        #expect(SpaceManagementPolicy.canAdd(to: Array(sixteen.dropLast()) + [makeDesktop(99, fullscreen: true)]))
    }
}

// After creating a desktop, the chosen name must go to exactly the new one.
@Suite struct CreatedDesktopTests {
    let before = [makeDesktop(1), makeDesktop(2)]
    let added = makeDesktop(5)

    @Test func findsTheNewDesktop() {
        #expect(SpaceManagementPolicy.createdDesktop(before: before, after: before + [added])?.key == "key-5")
        #expect(SpaceManagementPolicy.createdDesktop(before: before, after: [makeDesktop(2), added, makeDesktop(1)])?.id == 5,
                "Doesn't guess by position")
    }
    @Test func refusesAmbiguousChanges() {
        #expect(SpaceManagementPolicy.createdDesktop(before: before, after: before) == nil, "Nothing added")
        #expect(SpaceManagementPolicy.createdDesktop(before: before, after: before + [added, makeDesktop(6)]) == nil, "Two added")
        #expect(SpaceManagementPolicy.createdDesktop(before: before, after: [makeDesktop(1), added]) == nil, "One also removed")
        #expect(SpaceManagementPolicy.createdDesktop(before: before, after: before + [makeDesktop(7, fullscreen: true)]) == nil,
                "A full-screen app isn't a new desktop")
    }
}

@Suite struct NewDesktopFormTests {
    @Test func needsANonBlankName() {
        let form = DesktopCreationSession(displayIdentifier: "display-A")
        #expect(!form.canSubmit)
        form.name = " \n "
        #expect(!form.canSubmit)
        form.name = "  Design  "
        #expect(form.canSubmit && form.normalizedName == "Design")
    }
    @Test func preventsDoubleSubmit() {
        let form = DesktopCreationSession(displayIdentifier: "display-A")
        form.name = "Design"
        form.busy = true
        #expect(!form.canSubmit)
    }
    @Test func capsNameLengthAndKeepsDisplay() {
        let form = DesktopCreationSession(displayIdentifier: "display-A")
        form.name = String(repeating: "字", count: 90)
        #expect(form.normalizedName.count == DesktopStore.maxNameLength)
        #expect(form.displayIdentifier == "display-A")
    }
}
