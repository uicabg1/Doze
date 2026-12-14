//
//  TabsTests.swift
//  DozeTests
//

import Testing
import CoreGraphics
@testable import Doze

struct TabsTests {

    @Test("Each tab has a readable name for VoiceOver")
    func titles() {
        #expect(Tabs.allCases.map(\.title) == ["Wake up", "Bedtime", "Logs", "Energy", "Settings"])
    }

    @Test("The selected page rests in place")
    func selectedPageRestsInPlace() {
        #expect(Tabs.logs.restingOffset(selected: .logs) == 0)
    }

    @Test("Pages to the right of the selected one wait to the right, and the left ones to the left")
    func otherPagesWaitOnTheirSide() {
        #expect(Tabs.settings.restingOffset(selected: .logs) == Tabs.pageShift)
        #expect(Tabs.energyRegister.restingOffset(selected: .logs) == Tabs.pageShift)
        #expect(Tabs.wakeUp.restingOffset(selected: .logs) == -Tabs.pageShift)
        #expect(Tabs.bedTime.restingOffset(selected: .logs) == -Tabs.pageShift)
    }

    @Test("Moving right, the incoming page arrives from the right and the outgoing one leaves to the left")
    func movingRight() {
        let from = Tabs.wakeUp, to = Tabs.logs
        // Before: the incoming page waits on the right.
        #expect(to.restingOffset(selected: from) > 0)
        // After: the outgoing page ends on the left.
        #expect(from.restingOffset(selected: to) < 0)
    }

    @Test("Wake-up and Bedtime crossfade in place, so their shared arc transforms instead of doubling")
    func cycleScreensCrossfadeInPlace() {
        #expect(Tabs.bedTime.restingOffset(selected: .wakeUp) == 0)
        #expect(Tabs.wakeUp.restingOffset(selected: .bedTime) == 0)
    }

    @Test("Coming from another tab, the cycle screens still shift")
    func cycleScreensShiftFromOtherTabs() {
        #expect(Tabs.bedTime.restingOffset(selected: .logs) == -Tabs.pageShift)
        #expect(Tabs.wakeUp.restingOffset(selected: .settings) == -Tabs.pageShift)
        #expect(Tabs.logs.restingOffset(selected: .bedTime) == Tabs.pageShift)
    }

    @Test("The shift is small: 8 pt, so it reads as direction, not as a carousel")
    func shiftIsSmall() {
        #expect(Tabs.pageShift == 8)
    }
}
