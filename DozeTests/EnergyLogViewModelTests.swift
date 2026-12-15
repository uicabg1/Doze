//
//  EnergyLogViewModelTests.swift
//  DozeTests
//

import Testing
import Foundation
import SwiftData
@testable import Doze

@MainActor
struct EnergyLogViewModelTests {

    let utc = TimeZone(identifier: "UTC")!
    let locale = Locale(identifier: "en_US")
    let defaults: UserDefaults
    let container: ModelContainer
    let store: SleepLogStore

    init() throws {
        let suite = "EnergyLogViewModelTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)

        container = try ModelContainer(
            for: SleepRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        store = SleepLogStore(context: container.mainContext, calendar: calendar)
    }

    func date(day: Int = 14, hour: Int, minute: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func makeViewModel(now: Date) -> EnergyLogViewModel {
        let viewModel = EnergyLogViewModel(latencyMinutes: 15, locale: locale, timeZone: utc, defaults: defaults)
        viewModel.load(store: store, now: now)
        return viewModel
    }

    func normalized(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{202F}", with: " ")
    }

    // MARK: Suggested night (option B)

    @Test("With nothing logged today, the proposed night is only a suggestion")
    func proposedNightIsSuggested() {
        let viewModel = makeViewModel(now: date(hour: 9))
        #expect(viewModel.isSuggested)
    }

    @Test("Changing the wake-up time makes the night yours")
    func editingWakeTimeConfirmsNight() {
        let viewModel = makeViewModel(now: date(hour: 9))
        viewModel.setWakeTime(date(hour: 7, minute: 30), now: date(hour: 9))
        #expect(!viewModel.isSuggested)
    }

    @Test("Changing the bedtime makes the night yours")
    func editingBedTimeConfirmsNight() {
        let viewModel = makeViewModel(now: date(hour: 9))
        viewModel.setBedTime(date(day: 13, hour: 23, minute: 45))
        #expect(!viewModel.isSuggested)
    }

    @Test("Saving the suggestion makes it a logged night")
    func savingConfirmsNight() throws {
        let viewModel = makeViewModel(now: date(hour: 9))
        viewModel.select(.rested)
        try viewModel.save()
        #expect(!viewModel.isSuggested)
    }

    @Test("A night already logged today, even unrated from the alarm, is not a suggestion")
    func loggedNightIsNotSuggested() throws {
        _ = try store.saveWakeUp(bedTime: date(day: 13, hour: 23), wakeTime: date(hour: 7), latencyMinutes: 15)
        let viewModel = makeViewModel(now: date(hour: 9))
        #expect(!viewModel.isSuggested)
    }

    // MARK: Default night

    @Test("By default you woke up at the remembered wake-up time, once it has passed")
    func defaultWakeIsRememberedTime() {
        let viewModel = makeViewModel(now: date(hour: 9, minute: 20))
        #expect(viewModel.wakeTime == date(hour: 7))
    }

    @Test("The remembered time comes from Bedtime's setting")
    func usesBedtimeWakeUpSetting() {
        defaults.set(6 * 60 + 45, forKey: BedTimeViewModel.wakeUpMinutesKey)
        let viewModel = makeViewModel(now: date(hour: 9))
        #expect(viewModel.wakeTime == date(hour: 6, minute: 45))
    }

    @Test("Before the remembered time, you woke up just now, rounded down to 5 minutes")
    func defaultWakeIsNowWhenEarlier() {
        let viewModel = makeViewModel(now: date(hour: 6, minute: 23))
        #expect(viewModel.wakeTime == date(hour: 6, minute: 20))
    }

    @Test("By default you went to bed 5 cycles plus latency before waking up")
    func defaultBedTimeIsFiveCycles() {
        let viewModel = makeViewModel(now: date(hour: 9))
        #expect(viewModel.bedTime == date(day: 13, hour: 23, minute: 15))
        #expect(viewModel.sleepDurationText == "7 h 30 min")
    }

    @Test("The night reads as bedtime → wake-up time")
    func nightTexts() {
        let viewModel = makeViewModel(now: date(hour: 9))
        #expect(normalized(viewModel.bedTimeText) == "11:15 PM")
        #expect(normalized(viewModel.wakeTimeText) == "7:00 AM")
    }

    // MARK: Adjusting the night

    @Test("Picking a wake-up time keeps it in the past")
    func wakeTimeIsAlwaysInThePast() {
        let viewModel = makeViewModel(now: date(hour: 9))
        viewModel.setWakeTime(date(hour: 6, minute: 30), now: date(hour: 9))
        #expect(viewModel.wakeTime == date(hour: 6, minute: 30))

        // 10:00 has not happened yet today, so it was yesterday.
        viewModel.setWakeTime(date(hour: 10), now: date(hour: 9))
        #expect(viewModel.wakeTime == date(day: 13, hour: 10))
    }

    @Test("Picking a bedtime lands within the 24 hours before waking up")
    func bedTimeIsBeforeWakeTime() {
        let viewModel = makeViewModel(now: date(hour: 9))
        viewModel.setBedTime(date(hour: 22, minute: 40))
        #expect(viewModel.bedTime == date(day: 13, hour: 22, minute: 40))

        viewModel.setBedTime(date(hour: 1, minute: 5))
        #expect(viewModel.bedTime == date(hour: 1, minute: 5))
    }

    @Test("Moving the wake-up time keeps the bedtime before it")
    func wakeTimeChangeKeepsBedTimeBefore() {
        let viewModel = makeViewModel(now: date(hour: 9))
        viewModel.setBedTime(date(hour: 1))
        viewModel.setWakeTime(date(hour: 0, minute: 30), now: date(hour: 9))
        #expect(viewModel.bedTime < viewModel.wakeTime)
    }

    @Test("Sleep time subtracts the minutes it took to fall asleep")
    func sleepDurationSubtractsLatency() {
        let viewModel = makeViewModel(now: date(hour: 9))
        viewModel.setBedTime(date(day: 13, hour: 23, minute: 10))
        viewModel.setWakeTime(date(hour: 6, minute: 45), now: date(hour: 9))
        #expect(viewModel.sleepDurationText == "7 h 20 min")
    }

    // MARK: Saving

    @Test("Nothing to save until a level is picked")
    func cannotSaveWithoutLevel() {
        let viewModel = makeViewModel(now: date(hour: 9))
        #expect(viewModel.selectedLevel == nil)
        #expect(viewModel.canSave == false)
        #expect(viewModel.buttonTitle == "Save")

        viewModel.select(.rested)
        #expect(viewModel.canSave)
    }

    @Test("Saving stores the night and turns the button into 'Saved'")
    func savingStoresRecord() throws {
        let viewModel = makeViewModel(now: date(hour: 9))
        viewModel.select(.groggy)
        viewModel.note = "Up at 3 a.m."

        try viewModel.save()

        let record = try store.record(wokeUpOn: date(hour: 9))
        #expect(record?.energyLevel == 2)
        #expect(record?.note == "Up at 3 a.m.")
        #expect(record?.sleepLatencyMinutes == 15)
        #expect(viewModel.buttonTitle == "Saved")
        #expect(viewModel.canSave == false)
        #expect(viewModel.saveCount == 1)
    }

    @Test("After saving, any change can be saved again as an update")
    func changeAfterSavingIsAnUpdate() throws {
        let viewModel = makeViewModel(now: date(hour: 9))
        viewModel.select(.okay)
        try viewModel.save()

        viewModel.select(.rested)
        #expect(viewModel.canSave)
        #expect(viewModel.buttonTitle == "Update")

        viewModel.select(.okay)
        #expect(viewModel.canSave == false, "Back to what is saved: nothing to update")
    }

    @Test("Opening the screen again loads today's saved night")
    func loadsTodaysRecord() throws {
        try store.saveEnergy(
            .charged, note: "Slept like a log",
            bedTime: date(day: 13, hour: 22, minute: 50), wakeTime: date(hour: 6, minute: 35),
            latencyMinutes: 15
        )

        let viewModel = makeViewModel(now: date(hour: 12))

        #expect(viewModel.selectedLevel == .charged)
        #expect(viewModel.note == "Slept like a log")
        #expect(viewModel.bedTime == date(day: 13, hour: 22, minute: 50))
        #expect(viewModel.wakeTime == date(hour: 6, minute: 35))
        #expect(viewModel.buttonTitle == "Saved")
    }

    @Test("Yesterday's record does not count for today")
    func ignoresYesterday() throws {
        try store.saveEnergy(
            .charged, note: nil,
            bedTime: date(day: 12, hour: 23), wakeTime: date(day: 13, hour: 7),
            latencyMinutes: 15
        )

        let viewModel = makeViewModel(now: date(hour: 9))
        #expect(viewModel.selectedLevel == nil)
        #expect(viewModel.buttonTitle == "Save")
    }

    @Test("A day change resets the screen for the new morning")
    func newDayStartsFresh() throws {
        let viewModel = makeViewModel(now: date(hour: 9))
        viewModel.select(.okay)
        try viewModel.save()

        viewModel.load(store: store, now: date(day: 15, hour: 8))
        #expect(viewModel.selectedLevel == nil)
        #expect(viewModel.wakeTime == date(day: 15, hour: 7))
    }

    func preferences(latency: Int, plan: Int) -> SleepPreferences {
        let suite = "Preferences.\(UUID().uuidString)"
        let preferences = SleepPreferences(defaults: UserDefaults(suiteName: suite)!)
        preferences.latencyMinutes = latency
        preferences.planCycles = plan
        return preferences
    }

    @Test("The default night follows Settings: its plan and its latency")
    func defaultNightUsesSettings() {
        let viewModel = EnergyLogViewModel(preferences: preferences(latency: 30, plan: 4), locale: locale, timeZone: utc, defaults: defaults)
        viewModel.load(store: store, now: date(hour: 9, minute: 20))

        // Woke up at 7:00; 4 cycles (6 h) + 30 min before: 12:30 a.m.
        #expect(viewModel.bedTime == date(hour: 0, minute: 30))
        #expect(viewModel.latencyMinutes == 30)
    }
}
