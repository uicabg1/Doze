//
//  SettingsViewModelTests.swift
//  DozeTests
//

import Testing
import Foundation
import SwiftData
@testable import Doze

@MainActor
struct SettingsViewModelTests {

    let utc = TimeZone(identifier: "UTC")!
    let defaults: UserDefaults
    let preferences: SleepPreferences
    let container: ModelContainer
    let store: SleepLogStore

    init() throws {
        let suite = "SettingsViewModelTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        preferences = SleepPreferences(defaults: defaults)

        container = try ModelContainer(
            for: SleepRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        store = SleepLogStore(context: container.mainContext, calendar: calendar)
    }

    var now: Date { date(day: 14, hour: 10) }

    func date(month: Int = 12, day: Int, hour: Int, minute: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        return calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    /// A night of 7 h 45 min in bed with 15 min to fall asleep: 7 h 30 min asleep, 5 cycles.
    func insertNight(month: Int = 12, wakeDay: Int) {
        container.mainContext.insert(SleepRecord(
            bedTime: date(month: month, day: wakeDay, hour: 7).addingTimeInterval(-(7 * 60 + 45) * 60),
            wakeTime: date(month: month, day: wakeDay, hour: 7),
            energyLevel: 4,
            sleepLatencyMinutes: 15
        ))
    }

    func makeViewModel() -> SettingsViewModel {
        let viewModel = SettingsViewModel(preferences: preferences, timeZone: utc)
        viewModel.load(store: store, now: now)
        return viewModel
    }

    func csvRow(wakeDay: Int, energy: Int = 4) -> String {
        "2026-12-\(String(format: "%02d", wakeDay))T07:00:00Z,2026-12-\(String(format: "%02d", wakeDay - 1))T23:15:00Z,15,\(energy),"
    }

    // MARK: Your night

    @Test("The hero shows the latency, and swiping moves it 5 min a step")
    func shiftsLatency() {
        let viewModel = makeViewModel()
        #expect(viewModel.latencyMinutes == 15)

        viewModel.shiftLatency(bySteps: 2)
        #expect(viewModel.latencyMinutes == 25)
        #expect(preferences.latencyMinutes == 25)

        viewModel.shiftLatency(bySteps: -10)
        #expect(viewModel.latencyMinutes == 0)
    }

    @Test("The plan reads as cycles and time asleep")
    func planText() {
        let viewModel = makeViewModel()
        #expect(viewModel.planText == "5 cycles · 7 h 30 min of sleep")

        viewModel.changePlan(by: 1)
        #expect(preferences.planCycles == 6)
        #expect(viewModel.planText == "6 cycles · 9 h of sleep")
    }

    @Test("The plan buttons turn off at 3 and 7 cycles")
    func planLimits() {
        let viewModel = makeViewModel()
        viewModel.changePlan(by: -2)
        #expect(viewModel.canDecreasePlan == false)
        #expect(viewModel.canIncreasePlan == true)

        viewModel.changePlan(by: 4)
        #expect(viewModel.planCycles == 7)
        #expect(viewModel.canIncreasePlan == false)
    }

    // MARK: Your data

    @Test("The data line counts your nights", arguments: [(0, "No nights yet"), (1, "1 night · only on this iPhone"), (3, "3 nights · only on this iPhone")])
    func storageText(count: Int, expected: String) {
        for day in stride(from: 14, to: 14 - count, by: -1) { insertNight(wakeDay: day) }
        let viewModel = makeViewModel()
        #expect(viewModel.storageText == expected)
        #expect(viewModel.hasNights == (count > 0))
    }

    @Test("Holding About shows since when and how many cycles you have completed")
    func sinceText() {
        insertNight(wakeDay: 3)
        insertNight(wakeDay: 10)
        insertNight(wakeDay: 14)
        #expect(makeViewModel().sinceText == "Since Dec 3 · 15 cycles completed")
    }

    @Test("With no nights there is nothing to reveal")
    func sinceTextEmpty() {
        #expect(makeViewModel().sinceText == nil)
    }

    @Test("Exporting all nights writes every night, oldest first")
    func exportAll() throws {
        insertNight(month: 10, wakeDay: 2)
        insertNight(wakeDay: 14)
        let text = try makeViewModel().exportCSV(range: .allNights)
        let decoded = try SleepRecordCSV.decode(text)
        #expect(decoded.nights.map(\.wakeTime) == [date(month: 10, day: 2, hour: 7), date(day: 14, hour: 7)])
    }

    @Test("The last 30 nights are those you woke up from in the last 30 days")
    func exportLast30() throws {
        insertNight(month: 11, wakeDay: 14)   // 30 days before Dec 14: out
        insertNight(month: 11, wakeDay: 15)   // 29 days before: in
        insertNight(wakeDay: 14)
        let text = try makeViewModel().exportCSV(range: .last30Nights)
        let decoded = try SleepRecordCSV.decode(text)
        #expect(decoded.nights.map(\.wakeTime) == [date(month: 11, day: 15, hour: 7), date(day: 14, hour: 7)])
    }

    @Test("The exported file is named after today")
    func exportFilename() {
        #expect(makeViewModel().exportFilename == "Doze nights 2026-12-14")
    }

    @Test("Importing reports what came in and what was already here")
    func importReport() throws {
        insertNight(wakeDay: 12)
        let viewModel = makeViewModel()

        let text = "wake_time,bed_time,latency_min,energy,note\n\(csvRow(wakeDay: 11))\n\(csvRow(wakeDay: 12))\n\(csvRow(wakeDay: 13))\n"
        let message = try viewModel.importCSV(text)

        #expect(message == "Imported 2 nights · 1 already here")
        #expect(viewModel.storageText == "3 nights · only on this iPhone")
    }

    @Test("The import report only says what happened", arguments: [
        ([11], [Int](), "Imported 1 night"),
        ([11, 12], [12], "Imported 1 night · 1 already here"),
        ([12], [12], "All 1 night was already here"),
        ([12, 13], [12, 13], "All 2 nights were already here")
    ])
    func importMessages(rows: [Int], existing: [Int], expected: String) throws {
        for day in existing { insertNight(wakeDay: day) }
        let viewModel = makeViewModel()
        let text = "wake_time,bed_time,latency_min,energy,note\n" + rows.map { csvRow(wakeDay: $0) + "\n" }.joined()
        #expect(try viewModel.importCSV(text) == expected)
    }

    @Test("Skipped rows are mentioned")
    func importMentionsSkippedRows() throws {
        let viewModel = makeViewModel()
        let text = "wake_time,bed_time,latency_min,energy,note\n\(csvRow(wakeDay: 11))\n\(csvRow(wakeDay: 12, energy: 9))\n"
        #expect(try viewModel.importCSV(text) == "Imported 1 night · 1 row skipped")
    }

    @Test("A file that isn't a Doze export is refused")
    func importRejectsOtherFiles() {
        let viewModel = makeViewModel()
        #expect(throws: SleepRecordCSV.DecodingError.notADozeFile) {
            try viewModel.importCSV("date,hours\n")
        }
    }

    @Test("Delete all leaves the screen empty")
    func deleteAll() throws {
        insertNight(wakeDay: 13)
        insertNight(wakeDay: 14)
        let viewModel = makeViewModel()

        try viewModel.deleteAll()

        #expect(viewModel.hasNights == false)
        #expect(viewModel.sinceText == nil)
    }
}
