//
//  EditNightViewModelTests.swift
//  DozeTests
//

import Testing
import Foundation
import SwiftData
@testable import Doze

@MainActor
struct EditNightViewModelTests {

    let utc = TimeZone(identifier: "UTC")!
    let locale = Locale(identifier: "en_US")
    let defaults: UserDefaults
    let container: ModelContainer
    let store: SleepLogStore

    init() throws {
        let suite = "EditNightViewModelTests.\(UUID().uuidString)"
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

    func date(day: Int, hour: Int, minute: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func allRecords() throws -> [SleepRecord] {
        try container.mainContext.fetch(FetchDescriptor<SleepRecord>())
    }

    func makeRecord() -> SleepRecord {
        let record = SleepRecord(
            bedTime: date(day: 11, hour: 23, minute: 30), wakeTime: date(day: 12, hour: 7, minute: 20),
            energyLevel: 4, note: "Vivid dreams", sleepLatencyMinutes: 20
        )
        container.mainContext.insert(record)
        return record
    }

    func editing(_ record: SleepRecord) -> EditNightViewModel {
        EditNightViewModel(record: record, day: date(day: 12, hour: 0), locale: locale, timeZone: utc, defaults: defaults)
    }

    func adding(day: Int) -> EditNightViewModel {
        EditNightViewModel(record: nil, day: date(day: day, hour: 0), locale: locale, timeZone: utc, defaults: defaults)
    }

    // MARK: Starting values

    @Test("Editing starts from the record")
    func editPrefills() {
        let viewModel = editing(makeRecord())

        #expect(!viewModel.isNew)
        #expect(viewModel.title == "Edit night")
        #expect(viewModel.bedTime == date(day: 11, hour: 23, minute: 30))
        #expect(viewModel.wakeTime == date(day: 12, hour: 7, minute: 20))
        #expect(viewModel.latencyMinutes == 20)
        #expect(viewModel.energy == .rested)
        #expect(viewModel.note == "Vivid dreams")
        #expect(viewModel.dayText == "Woke up Saturday, Dec 12")
        #expect(viewModel.durationText == "7 h 30 min")
    }

    @Test("Adding a night proposes the remembered wake-up time and 5 cycles before it")
    func addDefaults() {
        defaults.set(6 * 60 + 30, forKey: BedTimeViewModel.wakeUpMinutesKey)

        let viewModel = adding(day: 11)

        #expect(viewModel.isNew)
        #expect(viewModel.title == "Add night")
        #expect(viewModel.wakeTime == date(day: 11, hour: 6, minute: 30))
        #expect(viewModel.bedTime == date(day: 10, hour: 22, minute: 45)) // 7 h 30 min + 15 min earlier
        #expect(viewModel.latencyMinutes == 15)
        #expect(viewModel.energy == nil)
        #expect(!viewModel.canSave, "Needs an energy rating first")
    }

    // MARK: Times

    @Test("Changing the wake-up time keeps the night on its day")
    func wakeTimeStaysOnDay() {
        let viewModel = editing(makeRecord())

        viewModel.setWakeTime(date(day: 3, hour: 6, minute: 5))

        #expect(viewModel.wakeTime == date(day: 12, hour: 6, minute: 5))
        #expect(viewModel.bedTime == date(day: 11, hour: 23, minute: 30))
    }

    @Test("The bedtime is the latest time of that hour before waking up")
    func bedTimeBeforeWaking() {
        let viewModel = editing(makeRecord())

        viewModel.setBedTime(date(day: 1, hour: 1, minute: 10))
        #expect(viewModel.bedTime == date(day: 12, hour: 1, minute: 10))

        viewModel.setBedTime(date(day: 1, hour: 22, minute: 0))
        #expect(viewModel.bedTime == date(day: 11, hour: 22, minute: 0))
    }

    @Test("Latency moves in 5-minute steps between 0 and 90")
    func latencyIsClamped() {
        let viewModel = editing(makeRecord())

        viewModel.setLatency(95)
        #expect(viewModel.latencyMinutes == 90)
        viewModel.setLatency(-5)
        #expect(viewModel.latencyMinutes == 0)
        viewModel.setLatency(23)
        #expect(viewModel.latencyMinutes == 25)
    }

    // MARK: Validation

    @Test("More than 16 hours in bed can't be saved")
    func tooLongIsInvalid() {
        let viewModel = editing(makeRecord())

        viewModel.setBedTime(date(day: 1, hour: 7, minute: 30)) // the day before, almost 24 h

        #expect(viewModel.problem == .tooLong)
        #expect(viewModel.problemText == "That's more than 16 hours in bed. Check the times.")
        #expect(!viewModel.canSave)
    }

    @Test("A night shorter than the time to fall asleep can't be saved")
    func noSleepIsInvalid() {
        let viewModel = editing(makeRecord())

        viewModel.setBedTime(date(day: 1, hour: 7, minute: 10)) // 10 min in bed, 20 to fall asleep

        #expect(viewModel.problem == .noSleep)
        #expect(!viewModel.canSave)
    }

    @Test("A valid, rated night can be saved")
    func validCanSave() {
        let viewModel = editing(makeRecord())
        #expect(viewModel.problem == nil)
        #expect(viewModel.canSave)
    }

    // MARK: Saving

    @Test("Saving an edit changes the record")
    func saveEdit() throws {
        let record = makeRecord()
        let viewModel = editing(record)
        viewModel.setBedTime(date(day: 1, hour: 0, minute: 40))
        viewModel.setLatency(10)
        viewModel.energy = .groggy
        viewModel.note = ""

        try viewModel.save(store: store)

        let records = try allRecords()
        #expect(records.count == 1)
        #expect(record.bedTime == date(day: 12, hour: 0, minute: 40))
        #expect(record.sleepLatencyMinutes == 10)
        #expect(record.energyLevel == 2)
        #expect(record.note == nil)
    }

    @Test("Saving a new night creates it on its day")
    func saveNew() throws {
        let viewModel = adding(day: 11)
        viewModel.energy = .okay

        try viewModel.save(store: store)

        let records = try allRecords()
        #expect(records.count == 1)
        #expect(records.first?.wakeTime == date(day: 11, hour: 7))
        #expect(records.first?.energyLevel == 3)
    }

    @Test("Deleting removes the night")
    func deleteNight() throws {
        let viewModel = editing(makeRecord())

        try viewModel.delete(store: store)

        #expect(try allRecords().isEmpty)
    }

    func preferences(latency: Int, plan: Int) -> SleepPreferences {
        let suite = "Preferences.\(UUID().uuidString)"
        let preferences = SleepPreferences(defaults: UserDefaults(suiteName: suite)!)
        preferences.latencyMinutes = latency
        preferences.planCycles = plan
        return preferences
    }

    @Test("A night added by hand follows Settings: its plan and its latency")
    func addingUsesSettings() {
        let viewModel = EditNightViewModel(
            record: nil, day: date(day: 12, hour: 0), preferences: preferences(latency: 30, plan: 4),
            locale: locale, timeZone: utc, defaults: defaults
        )
        #expect(viewModel.wakeTime == date(day: 12, hour: 7))
        #expect(viewModel.bedTime == date(day: 12, hour: 0, minute: 30))
        #expect(viewModel.latencyMinutes == 30)
    }
}
