import Foundation
import Testing
@testable import DeskNames

@Suite struct SwitchHUDTests {
    func shouldShow(previous: UInt64 = 1, previousDisplay: String? = "A", current: Desktop? = makeDesktop(2),
                    display: String = "A", enabled: Bool = true, busy: Bool = false) -> Bool {
        SwitchHUDPolicy.shouldShow(previousActive: previous, previousDisplay: previousDisplay,
                                   current: current, display: display, enabled: enabled, busy: busy)
    }

    @Test func showsWhenTheDesktopChanges() { #expect(shouldShow()) }
    @Test func hiddenWhenNothingChanged() { #expect(!shouldShow(current: makeDesktop(1))) }
    @Test func hiddenAtLaunch() { #expect(!shouldShow(previous: 0, previousDisplay: nil)) }
    @Test func hiddenWhenMovingToAnotherDisplay() { #expect(!shouldShow(display: "B")) }
    @Test func hiddenForFullScreenApps() { #expect(!shouldShow(current: makeDesktop(9, fullscreen: true))) }
    @Test func hiddenWhenTurnedOff() { #expect(!shouldShow(enabled: false)) }
    @Test func hiddenWhileAddingOrRemovingDesktops() { #expect(!shouldShow(busy: true)) }

    @Test func settingIsOnByDefaultAndRemembered() {
        let defaults = makeDefaults()
        #expect(SwitchHUDSettings(defaults: defaults).enabled)
        SwitchHUDSettings(defaults: defaults).enabled = false
        #expect(!SwitchHUDSettings(defaults: defaults).enabled)
    }
}
