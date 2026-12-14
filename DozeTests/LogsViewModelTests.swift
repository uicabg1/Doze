//
//  LogsViewModelTests.swift
//  DozeTests
//

import Testing
import Foundation
import SwiftData
@testable import Doze

@MainActor
struct LogsViewModelTests {

    let utc = TimeZone(identifier: "UTC")!
    let locale = Locale(identifier: "en_US")
    let container: ModelContainer
    let store: SleepLogStore
    /// Monday, December 14, 2026, mid-morning.
    let now: Date

    init() throws {
        container = try ModelContainer(
            for: SleepRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        store = SleepLogStore(context: container.mainContext, calendar: calendar)
        now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 10))!
    }

    func date(month: Int = 12, day: Int, hour: Int, minute: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        return calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    func startOfDay(month: Int = 12, _ day: Int) -> Date { date(month: month, day: day, hour: 0) }

    /// A night that ends on `wakeDay`, with 15 minutes to fall asleep.
    @discardableResult
    func insertNight(
        month: Int = 12, wakeDay: Int,
        bed: (Int, Int) = (23, 15), wake: (Int, Int) = (7, 0), energy: Int = 4
    ) -> SleepRecord {
        let bedDay = bed.0 >= 18 ? wakeDay - 1 : wakeDay
        let record = SleepRecord(
            bedTime: date(month: month, day: bedDay, hour: bed.0, minute: bed.1),
            wakeTime: date(month: month, day: wakeDay, hour: wake.0, minute: wake.1),
            energyLevel: energy, sleepLatencyMinutes: 15
        )
        container.mainContext.insert(record)
        return record
    }

    func makeViewModel() -> LogsViewModel {
        let viewModel = LogsViewModel(locale: locale, timeZone: utc)
        viewModel.load(store: store, now: now)
        return viewModel
    }

    func normalized(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{202F}", with: " ")
    }

    // MARK: Week

    @Test("The week is the 7 days ending today, oldest first, with gaps for nights not logged")
    func weekHasSevenDaysWithGaps() {
        insertNight(wakeDay: 14)
        insertNight(wakeDay: 12)
        insertNight(wakeDay: 7) // too old

        let viewModel = makeViewModel()

        #expect(viewModel.week.map(\.day) == (8...14).map { startOfDay($0) })
        #expect(viewModel.week.map { $0.record != nil } == [false, false, false, false, true, false, true])
    }

    @Test("Averages count only the logged nights")
    func averagesSkipGaps() {
        insertNight(wakeDay: 14, bed: (23, 15), wake: (7, 0), energy: 4)   // 7 h 30 min asleep
        insertNight(wakeDay: 12, bed: (0, 45), wake: (9, 10), energy: 5)   // 8 h 10 min
        insertNight(wakeDay: 10, bed: (0, 20), wake: (6, 45), energy: 2)   // 6 h 10 min

        let viewModel = makeViewModel()

        #expect(viewModel.averageMinutes == 437) // (450 + 490 + 370) / 3, rounded: 7 h 17 min
        #expect(viewModel.averageEnergyText == "3.7")
        #expect(viewModel.averageEnergyLevel == .rested)
        #expect(viewModel.loggedCount == 3)
    }

    @Test("With no records at all, the screen is empty")
    func emptyWithoutRecords() {
        let viewModel = makeViewModel()
        #expect(!viewModel.hasNights)
        #expect(viewModel.averageMinutes == nil)
    }

    @Test("Older nights still count as having nights, even with an empty week")
    func olderNightsAreNotEmpty() {
        insertNight(wakeDay: 2)
        let viewModel = makeViewModel()
        #expect(viewModel.hasNights)
        #expect(viewModel.loggedCount == 0)
        #expect(viewModel.weekSubtitle == "Tap a day to add it")
    }

    @Test("The subtitle says how many nights the average comes from")
    func weekSubtitle() {
        for day in 8...14 { insertNight(wakeDay: day) }
        #expect(makeViewModel().weekSubtitle == "average a night · plan 5 cycles (7 h 30 min)")

        try? store.delete(container.mainContext.fetch(FetchDescriptor<SleepRecord>()).first!)
        #expect(makeViewModel().weekSubtitle == "average of 6 nights · plan 5 cycles")
    }

    @Test("One logged night reads in singular")
    func singularSubtitle() {
        insertNight(wakeDay: 14)
        #expect(makeViewModel().weekSubtitle == "average of 1 night · plan 5 cycles")
    }

    // MARK: Selection and hero

    @Test("Nothing selected: the hero is the week's average")
    func heroIsWeekByDefault() {
        insertNight(wakeDay: 14)
        let viewModel = makeViewModel()

        #expect(viewModel.selectedNight == nil)
        #expect(viewModel.heroLabel == "LAST 7 NIGHTS")
        #expect(viewModel.heroMinutes == 450)
    }

    @Test("Selecting a logged night turns the hero into that night")
    func selectingLoggedNight() {
        insertNight(wakeDay: 14)
        insertNight(wakeDay: 12, bed: (0, 45), wake: (9, 10), energy: 5)
        let viewModel = makeViewModel()

        viewModel.select(startOfDay(12))

        #expect(viewModel.heroLabel == "SAT 12")
        #expect(viewModel.heroMinutes == 490)
        #expect(viewModel.isSelectedNightMissing == false)
        #expect(viewModel.selectedNight?.record?.energyLevel == 5)
    }

    @Test("Selecting a day with no record shows it as missing")
    func selectingMissingNight() {
        insertNight(wakeDay: 14)
        let viewModel = makeViewModel()

        viewModel.select(startOfDay(11))

        #expect(viewModel.heroLabel == "FRI 11")
        #expect(viewModel.isSelectedNightMissing)
        #expect(viewModel.heroMinutes == nil)
    }

    @Test("Selecting any time of a day picks that day; days outside the week are ignored")
    func selectionSnapsToDay() {
        let viewModel = makeViewModel()

        viewModel.select(date(day: 12, hour: 17, minute: 30))
        #expect(viewModel.selectedDay == startOfDay(12))

        viewModel.select(date(day: 3, hour: 9))
        #expect(viewModel.selectedDay == startOfDay(12))
    }

    @Test("Showing the week clears the selection")
    func showWeekClears() {
        let viewModel = makeViewModel()
        viewModel.select(startOfDay(12))
        viewModel.showWeek()
        #expect(viewModel.selectedDay == nil)
    }

    @Test("Reloading on a new day drops a selection that left the week")
    func reloadDropsOldSelection() {
        let viewModel = makeViewModel()
        viewModel.select(startOfDay(8))

        viewModel.load(store: store, now: date(day: 15, hour: 9))

        #expect(viewModel.selectedDay == nil)
    }

    // MARK: Night details

    @Test("A night's cycles are the whole 90-minute cycles slept")
    func wholeCycles() {
        let long = insertNight(wakeDay: 12, bed: (0, 45), wake: (9, 10))   // 8 h 10 min
        let short = insertNight(wakeDay: 10, bed: (0, 20), wake: (6, 45))  // 6 h 10 min
        let viewModel = makeViewModel()

        #expect(viewModel.cycles(of: long) == 5)
        #expect(viewModel.cycles(of: short) == 4)
    }

    @Test("Texts for a night: day, times and duration")
    func nightTexts() {
        let night = insertNight(wakeDay: 12, bed: (0, 45), wake: (9, 10))
        let viewModel = makeViewModel()

        #expect(viewModel.dayText(startOfDay(12)) == "Sat 12")
        #expect(normalized(viewModel.timeText(night.bedTime)) == "12:45 AM")
        #expect(viewModel.durationText(of: night) == "8 h 10 min")
    }

    // MARK: History

    @Test("All nights are grouped by month, newest first")
    func historyByMonth() {
        insertNight(month: 11, wakeDay: 30)
        insertNight(wakeDay: 1, bed: (0, 30))
        insertNight(wakeDay: 14)

        let viewModel = makeViewModel()

        #expect(viewModel.history.map(\.title) == ["December 2026", "November 2026"])
        #expect(viewModel.history.first?.nights.map(\.day) == [startOfDay(14), startOfDay(1)])
    }

    func preferences(latency: Int, plan: Int) -> SleepPreferences {
        let suite = "Preferences.\(UUID().uuidString)"
        let preferences = SleepPreferences(defaults: UserDefaults(suiteName: suite)!)
        preferences.latencyMinutes = latency
        preferences.planCycles = plan
        return preferences
    }

    @Test("The plan line and the chart's plan follow Settings")
    func planFollowsSettings() {
        let viewModel = LogsViewModel(preferences: preferences(latency: 15, plan: 6), locale: locale, timeZone: utc)
        viewModel.load(store: store, now: now)
        #expect(viewModel.planCycles == 6)
        #expect(viewModel.planHours == 9)
    }
}
