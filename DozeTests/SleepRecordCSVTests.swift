//
//  SleepRecordCSVTests.swift
//  DozeTests
//

import Testing
import Foundation
@testable import Doze

struct SleepRecordCSVTests {

    typealias Night = SleepRecordCSV.Night

    let header = "wake_time,bed_time,latency_min,energy,note"
    /// UTC−6, like Mexico City.
    let local = TimeZone(secondsFromGMT: -6 * 3600)!

    func date(day: Int, hour: Int, minute: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = local
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func night(day: Int = 14, note: String? = nil, energy: EnergyLevel = .rested, latency: Int = 15) -> Night {
        Night(
            bedTime: date(day: day - 1, hour: 23, minute: 15),
            wakeTime: date(day: day, hour: 7),
            latencyMinutes: latency,
            energy: energy,
            note: note
        )
    }

    // MARK: Encoding

    @Test("The file starts with the header and has one row per night, with local times and their offset")
    func encodesRows() {
        let text = SleepRecordCSV.encode([night()], timeZone: local)
        #expect(text == """
        \(header)
        2026-12-14T07:00:00-06:00,2026-12-13T23:15:00-06:00,15,4,

        """)
    }

    @Test("Nights are written oldest first")
    func encodesOldestFirst() {
        let text = SleepRecordCSV.encode([night(day: 14), night(day: 12)], timeZone: local)
        let rows = text.split(separator: "\n").dropFirst()
        #expect(rows.first?.hasPrefix("2026-12-12") == true)
        #expect(rows.last?.hasPrefix("2026-12-14") == true)
    }

    @Test("A note with commas, quotes or line breaks is quoted")
    func quotesNotes() {
        let text = SleepRecordCSV.encode([night(note: "Late dinner, \"heavy\"\nwoke at 3")], timeZone: local)
        #expect(text.hasSuffix(",4,\"Late dinner, \"\"heavy\"\"\nwoke at 3\"\n"))
    }

    @Test("A plain note is written as is")
    func plainNote() {
        let text = SleepRecordCSV.encode([night(note: "Slept fine")], timeZone: local)
        #expect(text.hasSuffix(",4,Slept fine\n"))
    }

    // MARK: Decoding

    @Test("What is exported is imported back the same")
    func roundTrip() throws {
        let nights = [
            night(day: 12, note: nil, energy: .groggy, latency: 0),
            night(day: 13, note: "Late dinner, \"heavy\"\nwoke at 3", energy: .charged, latency: 30),
            night(day: 14, note: "Slept fine")
        ]
        let decoded = try SleepRecordCSV.decode(SleepRecordCSV.encode(nights, timeZone: local))
        #expect(decoded.nights == nights)
        #expect(decoded.invalidRows == 0)
    }

    @Test("Windows line endings, a BOM and a trailing empty line are fine")
    func tolerantInput() throws {
        let text = "\u{FEFF}\(header)\r\n2026-12-14T07:00:00-06:00,2026-12-13T23:15:00-06:00,15,4,\r\n\r\n"
        let decoded = try SleepRecordCSV.decode(text)
        #expect(decoded.nights == [night()])
        #expect(decoded.invalidRows == 0)
    }

    @Test("Times in UTC are read as the same instant")
    func readsUTC() throws {
        let text = "\(header)\n2026-12-14T13:00:00Z,2026-12-14T05:15:00Z,15,4,\n"
        #expect(try SleepRecordCSV.decode(text).nights == [night()])
    }

    @Test("An empty note is no note")
    func emptyNoteIsNil() throws {
        let text = "\(header)\n2026-12-14T07:00:00-06:00,2026-12-13T23:15:00-06:00,15,4,\"\"\n"
        #expect(try SleepRecordCSV.decode(text).nights.first?.note == nil)
    }

    @Test("A file with only the header has no nights")
    func headerOnly() throws {
        let decoded = try SleepRecordCSV.decode("\(header)\n")
        #expect(decoded.nights.isEmpty)
        #expect(decoded.invalidRows == 0)
    }

    @Test("Rows that make no sense are skipped and counted", arguments: [
        "yesterday,2026-12-13T23:15:00-06:00,15,4,",                       // unreadable time
        "2026-12-14T07:00:00-06:00,2026-12-13T23:15:00-06:00,15,6,",       // energy out of 1–5
        "2026-12-14T07:00:00-06:00,2026-12-13T23:15:00-06:00,15,0,",       // not rated
        "2026-12-13T07:00:00-06:00,2026-12-13T23:15:00-06:00,15,4,",       // woke up before going to bed
        "2026-12-14T17:00:00-06:00,2026-12-13T23:15:00-06:00,15,4,",       // more than 16 h in bed
        "2026-12-14T07:00:00-06:00,2026-12-13T23:15:00-06:00,120,4,",      // latency over 90 min
        "2026-12-14T07:00:00-06:00,2026-12-13T23:15:00-06:00,-5,4,",       // negative latency
        "2026-12-14T07:00:00-06:00,2026-12-13T23:15:00-06:00,15",          // missing columns
        "2026-12-14T07:00:00-06:00,2026-12-13T23:15:00-06:00,15,4,note,x"  // extra column
    ])
    func skipsInvalidRows(row: String) throws {
        let text = "\(header)\n\(row)\n2026-12-14T07:00:00-06:00,2026-12-13T23:15:00-06:00,15,4,\n"
        let decoded = try SleepRecordCSV.decode(text)
        #expect(decoded.nights == [night()])
        #expect(decoded.invalidRows == 1)
    }

    @Test("A file that isn't a Doze export is rejected", arguments: [
        "",
        "date,hours\n2026-12-14,7.5\n",
        "Just some notes\n"
    ])
    func rejectsOtherFiles(text: String) {
        #expect(throws: SleepRecordCSV.DecodingError.notADozeFile) {
            try SleepRecordCSV.decode(text)
        }
    }
}
