//
//  BedTimeViewModelTests.swift
//  DozeTests
//

import Testing
import Foundation
@testable import Doze

@MainActor
struct BedTimeViewModelTests {

    let utc = TimeZone(identifier: "UTC")!
    let locale = Locale(identifier: "en_US")
    /// A fresh, empty store per test so the remembered wake-up time never leaks between tests.
    let defaults: UserDefaults

    init() {
        let suite = "BedTimeViewModelTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
    }

    /// Builds a fixed UTC date for deterministic tests.
    func date(hour: Int, minute: Int, day: Int = 12) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func makeViewModel(now: Date, locale: Locale? = nil) -> BedTimeViewModel {
        BedTimeViewModel(now: now, latencyMinutes: 15, locale: locale ?? self.locale, timeZone: utc, defaults: defaults)
    }

    /// Formatters may use a narrow no-break space before AM/PM.
    func normalized(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{202F}", with: " ")
    }

    // MARK: Defaults

    @Test("First launch: wake up at the next 7:00 AM with 5 cycles")
    func firstLaunch() {
        let viewModel = makeViewModel(now: date(hour: 21, minute: 0))

        #expect(viewModel.selectedCycles == 5)
        #expect(viewModel.availableCycles == Array(0...7))
        #expect(viewModel.wakeUpTime == date(hour: 7, minute: 0, day: 13))
        // 7:00 − (5 × 90 min + 15 min) = 23:15
        #expect(viewModel.bedTime == date(hour: 23, minute: 15))
    }

    @Test("Early in the morning the next 7:00 AM is today")
    func defaultsAfterMidnight() {
        let viewModel = makeViewModel(now: date(hour: 2, minute: 0, day: 13))

        #expect(viewModel.wakeUpTime == date(hour: 7, minute: 0, day: 13))
    }

    // MARK: Cycles

    @Test("Selecting cycles moves the bedtime back", arguments: [(0, 15), (1, 105), (3, 285), (7, 645)])
    func selectCycles(cycles: Int, minutes: Int) {
        let viewModel = makeViewModel(now: date(hour: 18, minute: 0))

        viewModel.select(cycles: cycles)

        #expect(viewModel.selectedCycles == cycles)
        #expect(viewModel.bedTime == date(hour: 7, minute: 0, day: 13).addingTimeInterval(TimeInterval(-minutes * 60)))
    }

    @Test("Cycles outside 0–7 are ignored", arguments: [8, -1, 12])
    func selectInvalidCycles(cycles: Int) {
        let viewModel = makeViewModel(now: date(hour: 21, minute: 0))

        viewModel.select(cycles: cycles)

        #expect(viewModel.selectedCycles == 5)
    }

    @Test("Sleep duration text", arguments: [(0, "0 min"), (1, "1 h 30 min"), (4, "6 h"), (5, "7 h 30 min"), (7, "10 h 30 min")])
    func sleepDurationText(cycles: Int, expected: String) {
        let viewModel = makeViewModel(now: date(hour: 21, minute: 0))

        viewModel.select(cycles: cycles)

        #expect(viewModel.sleepDurationText == expected)
    }

    @Test("Arc progress is the selected cycles over 7")
    func progress() {
        let viewModel = makeViewModel(now: date(hour: 21, minute: 0))

        viewModel.select(cycles: 0)
        #expect(viewModel.progress == 0)
        viewModel.select(cycles: 7)
        #expect(viewModel.progress == 1)
    }

    // MARK: Formatting

    @Test("Bedtime and wake-up time as short times")
    func texts() {
        let viewModel = makeViewModel(now: date(hour: 21, minute: 0))

        #expect(normalized(viewModel.bedTimeText) == "11:15 PM")
        #expect(normalized(viewModel.wakeUpTimeText) == "7:00 AM")
    }

    @Test("Bedtime is split into hour, minute and period (12-hour locale)")
    func timePartsTwelveHour() {
        let viewModel = makeViewModel(now: date(hour: 21, minute: 0))

        #expect(viewModel.bedTimeParts == ClockFormatter.TimeParts(hour: "11", minute: "15", period: "PM"))
    }

    @Test("Wake-up time is split into parts too, so it can be the hero")
    func wakeUpTimeParts() {
        let viewModel = makeViewModel(now: date(hour: 21, minute: 0))

        #expect(viewModel.wakeUpTimeParts == ClockFormatter.TimeParts(hour: "7", minute: "00", period: "AM"))
    }

    @Test("A 24-hour locale has no period")
    func timePartsTwentyFourHour() {
        let viewModel = makeViewModel(now: date(hour: 21, minute: 0), locale: Locale(identifier: "en_GB"))

        #expect(viewModel.bedTimeParts == ClockFormatter.TimeParts(hour: "23", minute: "15", period: nil))
    }

    @Test("An early wake-up time puts the bedtime on the day before")
    func crossesMidnightBackwards() {
        let now = date(hour: 18, minute: 0)
        let viewModel = makeViewModel(now: now)

        viewModel.setWakeUpTime(date(hour: 1, minute: 0), now: now)

        #expect(viewModel.wakeUpTime == date(hour: 1, minute: 0, day: 13))
        #expect(viewModel.bedTime == date(hour: 17, minute: 15))
    }

    // MARK: Picking the wake-up time

    @Test("A picked time is moved to its next occurrence")
    func setWakeUpTimeNextOccurrence() {
        let now = date(hour: 21, minute: 0)
        let viewModel = makeViewModel(now: now)

        // The wheel keeps today's date, so 6:30 AM arrives in the past.
        viewModel.setWakeUpTime(date(hour: 6, minute: 30), now: now)
        #expect(viewModel.wakeUpTime == date(hour: 6, minute: 30, day: 13))

        // A time later today stays today.
        viewModel.setWakeUpTime(date(hour: 22, minute: 30, day: 20), now: now)
        #expect(viewModel.wakeUpTime == date(hour: 22, minute: 30))
    }

    @Test("Swiping the hero time moves the wake-up time")
    func shiftWakeUpTime() {
        let now = date(hour: 21, minute: 0)
        let viewModel = makeViewModel(now: now)

        viewModel.shiftWakeUpTime(byMinutes: 30, now: now)
        #expect(viewModel.wakeUpTime == date(hour: 7, minute: 30, day: 13))
        #expect(viewModel.bedTime == date(hour: 23, minute: 45))

        viewModel.shiftWakeUpTime(byMinutes: -60, now: now)
        #expect(viewModel.wakeUpTime == date(hour: 6, minute: 30, day: 13))
    }

    @Test("Flipping AM/PM keeps the time in the coming 24 hours")
    func shiftPeriod() {
        let now = date(hour: 21, minute: 0)
        let viewModel = makeViewModel(now: now)

        // 7:00 AM → 7:00 PM, which is already past today, so tomorrow evening.
        viewModel.shiftWakeUpTime(byMinutes: 12 * 60, now: now)

        #expect(viewModel.wakeUpTime == date(hour: 19, minute: 0, day: 13))
    }

    @Test("When the clock passes the wake-up time it moves to the next day")
    func refreshRollsOver() {
        let viewModel = makeViewModel(now: date(hour: 6, minute: 0, day: 13))
        #expect(viewModel.wakeUpTime == date(hour: 7, minute: 0, day: 13))

        viewModel.refresh(now: date(hour: 7, minute: 1, day: 13))

        #expect(viewModel.wakeUpTime == date(hour: 7, minute: 0, day: 14))
    }

    // MARK: Remembering the wake-up time

    @Test("The last picked wake-up time is remembered")
    func remembersWakeUpTime() {
        let now = date(hour: 21, minute: 0)
        makeViewModel(now: now).setWakeUpTime(date(hour: 6, minute: 15), now: now)

        let reopened = makeViewModel(now: date(hour: 22, minute: 0, day: 14))

        #expect(reopened.wakeUpTime == date(hour: 6, minute: 15, day: 15))
    }

    @Test("A swiped wake-up time is remembered too")
    func remembersShiftedTime() {
        let now = date(hour: 21, minute: 0)
        makeViewModel(now: now).shiftWakeUpTime(byMinutes: -45, now: now)

        let reopened = makeViewModel(now: now)

        #expect(reopened.wakeUpTime == date(hour: 6, minute: 15, day: 13))
    }

    // MARK: Bedtime already past

    @Test("A bedtime still ahead is not past")
    func notPast() {
        let viewModel = makeViewModel(now: date(hour: 21, minute: 0))

        #expect(!viewModel.bedTimeHasPassed)
    }

    @Test("Past bedtime suggests the most cycles that still fit")
    func pastWithCyclesThatFit() {
        // 2:00 AM, wake at 7:00: 5 cycles → 11:15 PM (past). 3 cycles → 2:15 AM still fits.
        let viewModel = makeViewModel(now: date(hour: 2, minute: 0, day: 13))

        #expect(viewModel.bedTimeHasPassed)
        #expect(viewModel.cyclesThatStillFit == 3)

        viewModel.select(cycles: 3)
        #expect(!viewModel.bedTimeHasPassed)
    }

    @Test("Past bedtime with no full cycle left")
    func pastWithNoCycleThatFits() {
        // 6:00 AM, wake at 7:00: even 1 cycle (105 min) starts before now.
        let viewModel = makeViewModel(now: date(hour: 6, minute: 0, day: 13))

        #expect(viewModel.bedTimeHasPassed)
        #expect(viewModel.cyclesThatStillFit == nil)
    }

    @Test("Refreshing the clock can make the bedtime pass")
    func refreshMakesItPast() {
        let viewModel = makeViewModel(now: date(hour: 23, minute: 0))
        #expect(!viewModel.bedTimeHasPassed)

        viewModel.refresh(now: date(hour: 23, minute: 30))

        #expect(viewModel.bedTimeHasPassed)
        #expect(viewModel.cyclesThatStillFit == 4)
    }

    func preferences(latency: Int, plan: Int) -> SleepPreferences {
        let suite = "Preferences.\(UUID().uuidString)"
        let preferences = SleepPreferences(defaults: UserDefaults(suiteName: suite)!)
        preferences.latencyMinutes = latency
        preferences.planCycles = plan
        return preferences
    }

    @Test("Settings decide the latency and the cycles it opens with")
    func usesSettings() {
        let settings = preferences(latency: 30, plan: 4)
        let viewModel = BedTimeViewModel(now: date(hour: 21, minute: 0), preferences: settings, locale: locale, timeZone: utc, defaults: defaults)

        #expect(viewModel.selectedCycles == 4)
        // Wake up at 7:00 → 4 cycles (6 h) and 30 min before: 12:30 a.m.
        #expect(viewModel.bedTime == date(hour: 0, minute: 30, day: 13))
        #expect(viewModel.planCycles == 4)
    }
}
