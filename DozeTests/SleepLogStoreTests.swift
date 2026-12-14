//
//  SleepLogStoreTests.swift
//  DozeTests
//

import Testing
import Foundation
import SwiftData
@testable import Doze

@MainActor
struct SleepLogStoreTests {

    let utc = TimeZone(identifier: "UTC")!
    let container: ModelContainer
    let store: SleepLogStore

    init() throws {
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

    @Test("With no records, there is nothing for today")
    func emptyStoreHasNoRecord() throws {
        #expect(try store.record(wokeUpOn: date(day: 14, hour: 9)) == nil)
    }

    @Test("Saving creates a record with the night, level, note and latency")
    func savingCreatesRecord() throws {
        let saved = try store.saveEnergy(
            .rested, note: "Woke up once",
            bedTime: date(day: 13, hour: 23, minute: 10), wakeTime: date(day: 14, hour: 6, minute: 45),
            latencyMinutes: 15
        )

        let records = try allRecords()
        #expect(records.count == 1)
        #expect(saved.energyLevel == 4)
        #expect(saved.note == "Woke up once")
        #expect(saved.bedTime == date(day: 13, hour: 23, minute: 10))
        #expect(saved.wakeTime == date(day: 14, hour: 6, minute: 45))
        #expect(saved.sleepLatencyMinutes == 15)
    }

    @Test("A night is found by the day you woke up, not the day you went to bed")
    func recordIsFoundByWakeDay() throws {
        try store.saveEnergy(
            .okay, note: nil,
            bedTime: date(day: 13, hour: 23), wakeTime: date(day: 14, hour: 7),
            latencyMinutes: 15
        )

        #expect(try store.record(wokeUpOn: date(day: 14, hour: 20)) != nil)
        #expect(try store.record(wokeUpOn: date(day: 13, hour: 20)) == nil)
    }

    @Test("Saving again the same day updates that record instead of adding one")
    func savingTwiceUpdates() throws {
        try store.saveEnergy(
            .groggy, note: "Tired",
            bedTime: date(day: 13, hour: 23), wakeTime: date(day: 14, hour: 7),
            latencyMinutes: 15
        )
        try store.saveEnergy(
            .charged, note: "Better after coffee",
            bedTime: date(day: 13, hour: 22, minute: 30), wakeTime: date(day: 14, hour: 6, minute: 30),
            latencyMinutes: 15
        )

        let records = try allRecords()
        #expect(records.count == 1)
        #expect(records.first?.energyLevel == 5)
        #expect(records.first?.note == "Better after coffee")
        #expect(records.first?.wakeTime == date(day: 14, hour: 6, minute: 30))
    }

    @Test("A record created elsewhere (the wake-up notification) gets the energy added")
    func updatesNotificationRecord() throws {
        let fromNotification = SleepRecord(
            bedTime: date(day: 13, hour: 23), wakeTime: date(day: 14, hour: 7),
            energyLevel: 3, sleepLatencyMinutes: 20
        )
        container.mainContext.insert(fromNotification)

        try store.saveEnergy(
            .rested, note: nil,
            bedTime: date(day: 13, hour: 23), wakeTime: date(day: 14, hour: 7),
            latencyMinutes: 15
        )

        let records = try allRecords()
        #expect(records.count == 1)
        #expect(records.first?.energyLevel == 4)
        #expect(records.first?.sleepLatencyMinutes == 20, "Keeps the latency the record was made with")
    }

    @Test("A blank note is stored as no note")
    func blankNoteIsNil() throws {
        let saved = try store.saveEnergy(
            .okay, note: "  \n ",
            bedTime: date(day: 13, hour: 23), wakeTime: date(day: 14, hour: 7),
            latencyMinutes: 15
        )
        #expect(saved.note == nil)
    }

    @Test("The note is trimmed")
    func noteIsTrimmed() throws {
        let saved = try store.saveEnergy(
            .okay, note: "  Vivid dreams \n",
            bedTime: date(day: 13, hour: 23), wakeTime: date(day: 14, hour: 7),
            latencyMinutes: 15
        )
        #expect(saved.note == "Vivid dreams")
    }

    // MARK: Logs

    func insertNight(wakeDay: Int, energy: Int = 3) {
        container.mainContext.insert(SleepRecord(
            bedTime: date(day: wakeDay - 1, hour: 23), wakeTime: date(day: wakeDay, hour: 7),
            energyLevel: energy, sleepLatencyMinutes: 15
        ))
    }

    @Test("The nights in a range are those you woke up in it, oldest first")
    func recordsInRange() throws {
        for day in [6, 8, 11, 14, 15] { insertNight(wakeDay: day) }

        let nights = try store.records(wokeUpFrom: date(day: 8, hour: 12), through: date(day: 14, hour: 3))

        #expect(nights.map(\.wakeTime) == [8, 11, 14].map { date(day: $0, hour: 7) })
    }

    @Test("The whole history is newest first")
    func allRecordsNewestFirst() throws {
        for day in [11, 14, 8] { insertNight(wakeDay: day) }

        #expect(try store.allRecords().map(\.wakeTime) == [14, 11, 8].map { date(day: $0, hour: 7) })
    }

    @Test("Deleting a night removes it")
    func deleteRemovesNight() throws {
        insertNight(wakeDay: 14)
        let night = try #require(try store.record(wokeUpOn: date(day: 14, hour: 9)))

        try store.delete(night)

        #expect(try allRecords().isEmpty)
    }

    @Test("Saving a night with no record creates one with its latency")
    func saveNightCreates() throws {
        let saved = try store.saveNight(
            replacing: nil,
            bedTime: date(day: 10, hour: 23, minute: 40), wakeTime: date(day: 11, hour: 6, minute: 50),
            latencyMinutes: 20, energy: .groggy, note: " Late dinner "
        )

        #expect(try allRecords().count == 1)
        #expect(saved.sleepLatencyMinutes == 20)
        #expect(saved.energyLevel == 2)
        #expect(saved.note == "Late dinner")
    }

    @Test("Saving an edited night changes that record, latency included")
    func saveNightUpdates() throws {
        insertNight(wakeDay: 14, energy: 2)
        let night = try #require(try store.record(wokeUpOn: date(day: 14, hour: 9)))

        try store.saveNight(
            replacing: night,
            bedTime: date(day: 13, hour: 22, minute: 30), wakeTime: date(day: 14, hour: 6, minute: 15),
            latencyMinutes: 30, energy: .rested, note: ""
        )

        let records = try allRecords()
        #expect(records.count == 1)
        #expect(records.first?.bedTime == date(day: 13, hour: 22, minute: 30))
        #expect(records.first?.wakeTime == date(day: 14, hour: 6, minute: 15))
        #expect(records.first?.sleepLatencyMinutes == 30)
        #expect(records.first?.energyLevel == 4)
        #expect(records.first?.note == nil)
    }

    // MARK: Import and delete all

    func csvNight(wakeDay: Int, energy: EnergyLevel = .rested, note: String? = nil) -> SleepRecordCSV.Night {
        SleepRecordCSV.Night(
            bedTime: date(day: wakeDay - 1, hour: 23, minute: 30), wakeTime: date(day: wakeDay, hour: 6, minute: 45),
            latencyMinutes: 20, energy: energy, note: note
        )
    }

    @Test("Imported nights are saved as they came")
    func importSavesNights() throws {
        let summary = try store.importNights([csvNight(wakeDay: 12, note: "Slept fine"), csvNight(wakeDay: 13)])

        #expect(summary == SleepLogStore.ImportSummary(imported: 2, alreadyHere: 0))
        let night = try #require(try store.record(wokeUpOn: date(day: 12, hour: 9)))
        #expect(night.bedTime == date(day: 11, hour: 23, minute: 30))
        #expect(night.wakeTime == date(day: 12, hour: 6, minute: 45))
        #expect(night.sleepLatencyMinutes == 20)
        #expect(night.energyLevel == 4)
        #expect(night.note == "Slept fine")
    }

    @Test("A day that already has a night keeps the one you have")
    func importKeepsExistingDays() throws {
        insertNight(wakeDay: 13, energy: 2)

        let summary = try store.importNights([csvNight(wakeDay: 12), csvNight(wakeDay: 13, energy: .charged)])

        #expect(summary == SleepLogStore.ImportSummary(imported: 1, alreadyHere: 1))
        #expect(try allRecords().count == 2)
        #expect(try store.record(wokeUpOn: date(day: 13, hour: 9))?.energyLevel == 2)
    }

    @Test("Two rows for the same day in one file count once")
    func importSkipsRepeatedDaysInFile() throws {
        let summary = try store.importNights([csvNight(wakeDay: 12), csvNight(wakeDay: 12, energy: .drained)])

        #expect(summary == SleepLogStore.ImportSummary(imported: 1, alreadyHere: 1))
        #expect(try allRecords().count == 1)
    }

    @Test("Delete all leaves no nights")
    func deleteAllRemovesEverything() throws {
        for day in [10, 12, 14] { insertNight(wakeDay: day) }

        try store.deleteAll()

        #expect(try allRecords().isEmpty)
    }
}
