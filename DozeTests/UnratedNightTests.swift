//
//  UnratedNightTests.swift
//  DozeTests
//

import Testing
import Foundation
import SwiftData
@testable import Doze

/// "I'm up" on the alarm logs the night before you rate it (energy 0, ADR-006). Every
/// place that reads energy must treat it as "not rated yet", never as a 0.
@MainActor
struct UnratedNightTests {
    let utc = TimeZone(identifier: "UTC")!
    let locale = Locale(identifier: "en_US")
    let container: ModelContainer
    let store: SleepLogStore
    let defaults: UserDefaults

    init() throws {
        container = try ModelContainer(for: SleepRecord.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        store = SleepLogStore(context: container.mainContext, calendar: calendar)
        let suite = "UnratedNightTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
    }

    func date(day: Int, hour: Int, minute: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func allRecords() throws -> [SleepRecord] {
        try container.mainContext.fetch(FetchDescriptor<SleepRecord>())
    }

    // MARK: Store

    @Test("Waking up creates today's night without a rating")
    func wakeUpCreatesUnratedNight() throws {
        let night = try store.saveWakeUp(bedTime: date(day: 13, hour: 23, minute: 15), wakeTime: date(day: 14, hour: 7, minute: 4), latencyMinutes: 15)

        #expect(try allRecords().count == 1)
        #expect(night.energyLevel == EnergyLevel.unrated)
        #expect(EnergyLevel(rawValue: night.energyLevel) == nil)
        #expect(night.wakeTime == date(day: 14, hour: 7, minute: 4))
        #expect(night.sleepLatencyMinutes == 15)
    }

    @Test("Waking up on a day already logged updates its times and keeps the rating and note")
    func wakeUpKeepsRating() throws {
        try store.saveEnergy(.rested, note: "Calm", bedTime: date(day: 13, hour: 23), wakeTime: date(day: 14, hour: 6), latencyMinutes: 10)
        try store.saveWakeUp(bedTime: date(day: 13, hour: 23, minute: 15), wakeTime: date(day: 14, hour: 7, minute: 4), latencyMinutes: 15)

        let records = try allRecords()
        #expect(records.count == 1)
        #expect(records.first?.energyLevel == EnergyLevel.rested.rawValue)
        #expect(records.first?.note == "Calm")
        #expect(records.first?.wakeTime == date(day: 14, hour: 7, minute: 4))
        #expect(records.first?.bedTime == date(day: 13, hour: 23, minute: 15))
    }

    // MARK: Averages

    @Test("Unrated nights don't pull the energy average down")
    func averageSkipsUnrated() {
        let records = [
            SleepRecord(bedTime: date(day: 12, hour: 23), wakeTime: date(day: 13, hour: 7), energyLevel: 4, sleepLatencyMinutes: 15),
            SleepRecord(bedTime: date(day: 13, hour: 23), wakeTime: date(day: 14, hour: 7), energyLevel: EnergyLevel.unrated, sleepLatencyMinutes: 15)
        ]
        #expect(SleepMetrics().averageEnergyLevel(records: records) == 4)
    }

    @Test("Logs shows no energy average while every night of the week is unrated")
    func logsWithOnlyUnratedNights() throws {
        try store.saveWakeUp(bedTime: date(day: 13, hour: 23), wakeTime: date(day: 14, hour: 7), latencyMinutes: 15)
        let viewModel = LogsViewModel(locale: locale, timeZone: utc)
        viewModel.load(store: store, now: date(day: 14, hour: 10))

        #expect(viewModel.loggedCount == 1)
        #expect(viewModel.averageEnergy == nil)
        #expect(viewModel.averageMinutes != nil)
    }

    // MARK: Energy screen

    @Test("Energy opens the confirmed night unrated, ready to be saved once you rate it")
    func energyLoadsUnratedNight() throws {
        try store.saveWakeUp(bedTime: date(day: 13, hour: 23, minute: 15), wakeTime: date(day: 14, hour: 7, minute: 4), latencyMinutes: 15)
        let viewModel = EnergyLogViewModel(latencyMinutes: 15, locale: locale, timeZone: utc, defaults: defaults)
        viewModel.load(store: store, now: date(day: 14, hour: 7, minute: 10))

        #expect(viewModel.wakeTime == date(day: 14, hour: 7, minute: 4))
        #expect(viewModel.selectedLevel == nil)
        #expect(viewModel.buttonTitle == "Save")
        #expect(!viewModel.isSaved)
        #expect(!viewModel.canSave)

        viewModel.select(.groggy)
        #expect(viewModel.canSave)
        #expect(viewModel.buttonTitle == "Save")
        try viewModel.save()
        #expect(try allRecords().count == 1)
        #expect(try allRecords().first?.energyLevel == EnergyLevel.groggy.rawValue)
    }

    // MARK: CSV

    @Test("An unrated night is exported with an empty energy and comes back unrated")
    func csvRoundTrip() throws {
        let record = SleepRecord(bedTime: date(day: 13, hour: 23), wakeTime: date(day: 14, hour: 7), energyLevel: EnergyLevel.unrated, sleepLatencyMinutes: 15)
        let night = try #require(SleepRecordCSV.Night(record: record))
        #expect(night.energy == nil)

        let text = SleepRecordCSV.encode([night], timeZone: utc)
        #expect(text.contains(",15,,"))
        let decoded = try SleepRecordCSV.decode(text)
        #expect(decoded.nights == [night])
        #expect(decoded.invalidRows == 0)

        let summary = try store.importNights(decoded.nights)
        #expect(summary.imported == 1)
        #expect(try allRecords().first?.energyLevel == EnergyLevel.unrated)
    }

    @Test("An energy outside 1–5 is still an invalid row")
    func csvRejectsBadEnergy() throws {
        let text = """
        wake_time,bed_time,latency_min,energy,note
        2026-12-14T07:00:00Z,2026-12-13T23:15:00Z,15,0,
        """
        #expect(try SleepRecordCSV.decode(text).invalidRows == 1)
    }
}
