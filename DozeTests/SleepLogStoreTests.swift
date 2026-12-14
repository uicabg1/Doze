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
}
