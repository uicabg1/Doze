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

    func makeViewModel(now: Date, locale: Locale? = nil) -> WakeUpViewModel {
        WakeUpViewModel(now: now, latencyMinutes: 15, locale: locale ?? self.locale, timeZone: utc)
    }

    /// Formatters may use a narrow no-break space before AM/PM.
    func normalized(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{202F}", with: " ")
    }

    // MARK: Cycles

    @Test("Defaults to 5 cycles, following the current time")
    func defaults() {
        let now = date(hour: 23, minute: 0)
        let viewModel = makeViewModel(now: now)

        #expect(viewModel.selectedCycles == 5)
        #expect(viewModel.availableCycles == Array(0...7))
        #expect(viewModel.followsCurrentTime)
        #expect(viewModel.bedTime == now)
        // 5 × 90 min + 15 min latency = 465 min
        #expect(viewModel.wakeUpTime == now.addingTimeInterval(465 * 60))
    }

    @Test("Selecting cycles changes the wake-up time", arguments: [(0, 15), (1, 105), (3, 285), (7, 645)])
    func selectCycles(cycles: Int, minutes: Int) {
        let now = date(hour: 23, minute: 0)
        let viewModel = makeViewModel(now: now)

        viewModel.select(cycles: cycles)

        #expect(viewModel.selectedCycles == cycles)
        #expect(viewModel.wakeUpTime == now.addingTimeInterval(TimeInterval(minutes * 60)))
    }

    @Test("Cycles outside 0–7 are ignored", arguments: [8, -1, 12])
    func selectInvalidCycles(cycles: Int) {
        let viewModel = makeViewModel(now: date(hour: 23, minute: 0))

        viewModel.select(cycles: cycles)

        #expect(viewModel.selectedCycles == 5)
    }

    @Test("Estimated sleep text", arguments: [(0, "0 min"), (1, "1 h 30 min"), (4, "6 h"), (5, "7 h 30 min"), (7, "10 h 30 min")])
    func estimatedSleepText(cycles: Int, expected: String) {
        let viewModel = makeViewModel(now: date(hour: 23, minute: 0))

        viewModel.select(cycles: cycles)

        #expect(viewModel.estimatedSleepText == expected)
    }

    @Test("Arc progress is the selected cycles over 7")
    func progress() {
        let viewModel = makeViewModel(now: date(hour: 23, minute: 0))

        viewModel.select(cycles: 0)
        #expect(viewModel.progress == 0)

        viewModel.select(cycles: 7)
        #expect(viewModel.progress == 1)
    }

    // MARK: Formatting

    @Test("Wake-up time is formatted as a short time")
    func wakeUpTimeText() {
        // 23:30 + 465 min = 07:15
        let viewModel = makeViewModel(now: date(hour: 23, minute: 30))

        #expect(normalized(viewModel.wakeUpTimeText) == "7:15 AM")
    }

    @Test("Wake-up time is split into hour, minute and period (12-hour locale)")
    func timePartsTwelveHour() {
        let viewModel = makeViewModel(now: date(hour: 23, minute: 30))

        #expect(viewModel.wakeUpTimeParts == WakeUpViewModel.TimeParts(hour: "7", minute: "15", period: "AM"))
    }

    @Test("A 24-hour locale has no period")
    func timePartsTwentyFourHour() {
        let viewModel = makeViewModel(now: date(hour: 23, minute: 30), locale: Locale(identifier: "en_GB"))

        #expect(viewModel.wakeUpTimeParts == WakeUpViewModel.TimeParts(hour: "07", minute: "15", period: nil))
    }

    @Test("Crossing midnight lands on the next day")
    func crossesMidnight() {
        let viewModel = makeViewModel(now: date(hour: 23, minute: 50))

        #expect(viewModel.wakeUpTime == date(hour: 7, minute: 35, day: 13))
    }

    // MARK: Hidden bedtime shift (swiping the hero time)

    @Test("Shifting the time moves the bedtime and stops following now")
    func shiftForward() {
        let now = date(hour: 23, minute: 0)
        let viewModel = makeViewModel(now: now)

        viewModel.shiftBedTime(byMinutes: 60, now: now)

        #expect(!viewModel.followsCurrentTime)
        #expect(viewModel.bedTime == date(hour: 0, minute: 0, day: 13))
        #expect(viewModel.wakeUpTime == date(hour: 7, minute: 45, day: 13))
    }

    @Test("A bedtime shortly in the past stays on the same day")
    func shiftRecentPast() {
        let now = date(hour: 23, minute: 0)
        let viewModel = makeViewModel(now: now)

        viewModel.shiftBedTime(byMinutes: -30, now: now)

        #expect(viewModel.bedTime == date(hour: 22, minute: 30))
    }

    @Test("A bedtime far in the past wraps to the coming day")
    func shiftWrapsPast() {
        let now = date(hour: 23, minute: 0)
        let viewModel = makeViewModel(now: now)

        viewModel.shiftBedTime(byMinutes: -120, now: now)

        #expect(viewModel.bedTime == date(hour: 21, minute: 0, day: 13))
    }

    @Test("Switching AM/PM moves the bedtime 12 hours")
    func shiftPeriod() {
        let now = date(hour: 23, minute: 0)
        let viewModel = makeViewModel(now: now)

        viewModel.shiftBedTime(byMinutes: 12 * 60, now: now)

        #expect(viewModel.bedTime == date(hour: 11, minute: 0, day: 13))
        #expect(viewModel.wakeUpTimeParts.period == "PM")
    }

    @Test("Refreshing only moves the bedtime while it follows now")
    func refresh() {
        let now = date(hour: 21, minute: 0)
        let viewModel = makeViewModel(now: now)
        let later = date(hour: 21, minute: 5)

        viewModel.refresh(now: later)
        #expect(viewModel.bedTime == later)

        viewModel.shiftBedTime(byMinutes: 60, now: later)
        viewModel.refresh(now: date(hour: 21, minute: 10))
        #expect(viewModel.bedTime == date(hour: 22, minute: 5))
    }

    @Test("Reset to now follows the current time again")
    func resetToNow() {
        let now = date(hour: 21, minute: 0)
        let viewModel = makeViewModel(now: now)
        viewModel.shiftBedTime(byMinutes: 90, now: now)
        let later = date(hour: 21, minute: 20)

        viewModel.resetToNow(later)

        #expect(viewModel.followsCurrentTime)
        #expect(viewModel.bedTime == later)
    }

    @Test("Bedtime text says Now while following the current time")
    func bedTimeText() {
        let now = date(hour: 21, minute: 0)
        let viewModel = makeViewModel(now: now)
        #expect(viewModel.bedTimeText == "Now")

        viewModel.shiftBedTime(byMinutes: 105, now: now)
        #expect(normalized(viewModel.bedTimeText) == "10:45 PM")
    }

    // MARK: Hidden bedtime picker (tapping the hero time)

    @Test("Picking a bedtime stops following now")
    func setBedTime() {
        let now = date(hour: 21, minute: 0)
        let viewModel = makeViewModel(now: now)

        viewModel.setBedTime(date(hour: 22, minute: 45), now: now)

        #expect(!viewModel.followsCurrentTime)
        #expect(viewModel.bedTime == date(hour: 22, minute: 45))
    }

    @Test("A picked time after midnight means the coming night")
    func setBedTimeAfterMidnight() {
        let now = date(hour: 23, minute: 0)
        let viewModel = makeViewModel(now: now)

        // The wheel keeps today's date, so 00:30 arrives in the past.
        viewModel.setBedTime(date(hour: 0, minute: 30), now: now)

        #expect(viewModel.bedTime == date(hour: 0, minute: 30, day: 13))
    }

    func preferences(latency: Int, plan: Int) -> SleepPreferences {
        let suite = "Preferences.\(UUID().uuidString)"
        let preferences = SleepPreferences(defaults: UserDefaults(suiteName: suite)!)
        preferences.latencyMinutes = latency
        preferences.planCycles = plan
        return preferences
    }

    @Test("Settings decide the latency and the cycles it opens with, and a change shows up right away")
    func usesSettings() {
        let settings = preferences(latency: 30, plan: 6)
        let viewModel = WakeUpViewModel(now: date(hour: 23, minute: 0), preferences: settings, locale: locale, timeZone: utc)

        #expect(viewModel.selectedCycles == 6)
        #expect(viewModel.wakeUpTime == date(hour: 8, minute: 30, day: 13))

        settings.latencyMinutes = 10
        #expect(viewModel.wakeUpTime == date(hour: 8, minute: 10, day: 13))
        #expect(viewModel.planCycles == 6)
    }
}
