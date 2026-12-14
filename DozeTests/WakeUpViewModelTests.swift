//
//  WakeUpViewModelTests.swift
//  DozeTests
//

import Testing
import Foundation
@testable import Doze

@MainActor
struct WakeUpViewModelTests {

    let utc = TimeZone(identifier: "UTC")!
    let locale = Locale(identifier: "en_US")

    /// Builds a fixed UTC date for deterministic tests.
    func date(hour: Int, minute: Int, day: Int = 12) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func makeViewModel(now: Date) -> WakeUpViewModel {
        WakeUpViewModel(now: now, latencyMinutes: 15, locale: locale, timeZone: utc)
    }

    /// Formatters may use a narrow no-break space before AM/PM.
    func normalized(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{202F}", with: " ")
    }

    @Test("Defaults to 5 cycles, following the current time")
    func defaults() {
        let now = date(hour: 23, minute: 0)
        let viewModel = makeViewModel(now: now)

        #expect(viewModel.selectedCycles == 5)
        #expect(viewModel.availableCycles == [3, 4, 5, 6, 7])
        #expect(viewModel.followsCurrentTime)
        #expect(viewModel.bedTime == now)
        // 5 × 90 min + 15 min latency = 465 min
        #expect(viewModel.wakeUpTime == now.addingTimeInterval(465 * 60))
    }

    @Test("Selecting cycles changes the wake-up time")
    func selectCycles() {
        let now = date(hour: 23, minute: 0)
        let viewModel = makeViewModel(now: now)

        viewModel.select(cycles: 3)

        #expect(viewModel.selectedCycles == 3)
        // 3 × 90 + 15 = 285 min
        #expect(viewModel.wakeUpTime == now.addingTimeInterval(285 * 60))
    }

    @Test("Cycles outside the available range are ignored", arguments: [0, 2, 8, -1])
    func selectInvalidCycles(cycles: Int) {
        let viewModel = makeViewModel(now: date(hour: 23, minute: 0))

        viewModel.select(cycles: cycles)

        #expect(viewModel.selectedCycles == 5)
    }

    @Test("Estimated sleep text", arguments: [(3, "4 h 30 min"), (4, "6 h"), (5, "7 h 30 min"), (7, "10 h 30 min")])
    func estimatedSleepText(cycles: Int, expected: String) {
        let viewModel = makeViewModel(now: date(hour: 23, minute: 0))

        viewModel.select(cycles: cycles)

        #expect(viewModel.estimatedSleepText == expected)
    }

    @Test("Arc progress is the selected cycles over the maximum")
    func progress() {
        let viewModel = makeViewModel(now: date(hour: 23, minute: 0))

        viewModel.select(cycles: 7)
        #expect(viewModel.progress == 1)

        viewModel.select(cycles: 3)
        #expect(abs(viewModel.progress - 3.0 / 7.0) < 0.0001)
    }

    @Test("Wake-up time is formatted as a short time")
    func wakeUpTimeText() {
        // 23:30 + 465 min = 07:15
        let viewModel = makeViewModel(now: date(hour: 23, minute: 30))

        #expect(normalized(viewModel.wakeUpTimeText) == "7:15 AM")
    }

    @Test("Crossing midnight lands on the next day")
    func crossesMidnight() {
        let viewModel = makeViewModel(now: date(hour: 23, minute: 50))

        #expect(viewModel.wakeUpTime == date(hour: 7, minute: 35, day: 13))
        #expect(normalized(viewModel.wakeUpTimeText) == "7:35 AM")
    }

    @Test("Setting a bedtime stops following the current time")
    func setBedTime() {
        let viewModel = makeViewModel(now: date(hour: 21, minute: 0))
        let chosen = date(hour: 22, minute: 45)

        viewModel.setBedTime(chosen, now: date(hour: 21, minute: 0))

        #expect(!viewModel.followsCurrentTime)
        #expect(viewModel.bedTime == chosen)
        #expect(viewModel.wakeUpTime == chosen.addingTimeInterval(465 * 60))
    }

    @Test("A bedtime picked after midnight rolls over to the next day")
    func setBedTimeAfterMidnight() {
        let now = date(hour: 23, minute: 0)
        let viewModel = makeViewModel(now: now)

        // The wheel keeps today's date, so 00:30 arrives 22.5 h in the past.
        viewModel.setBedTime(date(hour: 0, minute: 30), now: now)

        #expect(viewModel.bedTime == date(hour: 0, minute: 30, day: 13))
    }

    @Test("A bedtime shortly in the past stays on the same day")
    func setBedTimeRecentPast() {
        let now = date(hour: 23, minute: 0)
        let viewModel = makeViewModel(now: now)

        viewModel.setBedTime(date(hour: 22, minute: 30), now: now)

        #expect(viewModel.bedTime == date(hour: 22, minute: 30))
    }

    @Test("Refreshing only moves the bedtime while it follows the current time")
    func refresh() {
        let viewModel = makeViewModel(now: date(hour: 21, minute: 0))
        let later = date(hour: 21, minute: 5)

        viewModel.refresh(now: later)
        #expect(viewModel.bedTime == later)

        let chosen = date(hour: 22, minute: 45)
        viewModel.setBedTime(chosen, now: later)
        viewModel.refresh(now: date(hour: 21, minute: 10))
        #expect(viewModel.bedTime == chosen)
    }

    @Test("Reset to now follows the current time again")
    func resetToNow() {
        let viewModel = makeViewModel(now: date(hour: 21, minute: 0))
        viewModel.setBedTime(date(hour: 22, minute: 45), now: date(hour: 21, minute: 0))
        let now = date(hour: 21, minute: 20)

        viewModel.resetToNow(now)

        #expect(viewModel.followsCurrentTime)
        #expect(viewModel.bedTime == now)
    }

    @Test("Bedtime text says Now while following the current time")
    func bedTimeText() {
        let viewModel = makeViewModel(now: date(hour: 21, minute: 0))
        #expect(viewModel.bedTimeText == "Now")

        viewModel.setBedTime(date(hour: 22, minute: 45), now: date(hour: 21, minute: 0))
        #expect(normalized(viewModel.bedTimeText) == "10:45 PM")
    }

    @Test("Bedtime prompt reads naturally above the hero time")
    func bedTimePrompt() {
        let viewModel = makeViewModel(now: date(hour: 21, minute: 0))
        #expect(viewModel.bedTimePrompt == "If you fall asleep now")

        viewModel.setBedTime(date(hour: 22, minute: 45), now: date(hour: 21, minute: 0))
        #expect(normalized(viewModel.bedTimePrompt) == "If you fall asleep at 10:45 PM")
    }
}
