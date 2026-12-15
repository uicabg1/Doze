//
//  SleepRecordCSV.swift
//  Doze
//
//  The export and backup file (ADR-005): one row per night, oldest first.
//  wake_time,bed_time,latency_min,energy,note
//  An empty energy is a night not rated yet (ADR-006).
//

import Foundation

nonisolated enum SleepRecordCSV {
    /// One night as it travels in the file, apart from SwiftData.
    struct Night: Equatable, Sendable {
        let bedTime: Date
        let wakeTime: Date
        let latencyMinutes: Int
        /// `nil` for a night logged from the alarm and not rated yet.
        let energy: EnergyLevel?
        let note: String?
    }

    struct Decoded: Equatable, Sendable {
        let nights: [Night]
        /// Rows that were skipped because they make no sense.
        let invalidRows: Int
    }

    enum DecodingError: Error, Equatable {
        /// The first row isn't the Doze header.
        case notADozeFile
    }

    static let columns = ["wake_time", "bed_time", "latency_min", "energy", "note"]
    static let fileExtension = "csv"

    /// Same limits as editing a night by hand.
    static let maxMinutesInBed = 16 * 60
    static let latencyRange = 0...90

    // MARK: Encoding

    static func encode(_ nights: [Night], timeZone: TimeZone = .autoupdatingCurrent) -> String {
        let formatter = dateFormatter(timeZone: timeZone)
        var text = columns.joined(separator: ",") + "\n"
        for night in nights.sorted(by: { $0.wakeTime < $1.wakeTime }) {
            let fields = [
                formatter.string(from: night.wakeTime),
                formatter.string(from: night.bedTime),
                String(night.latencyMinutes),
                night.energy.map { String($0.rawValue) } ?? "",
                escaped(night.note ?? "")
            ]
            text += fields.joined(separator: ",") + "\n"
        }
        return text
    }

    private static func escaped(_ field: String) -> String {
        guard field.contains(where: { $0 == "," || $0 == "\"" || $0.isNewline }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    // MARK: Decoding

    static func decode(_ text: String) throws -> Decoded {
        var rows = records(in: text)
        guard let header = rows.first, header == columns else { throw DecodingError.notADozeFile }
        rows.removeFirst()

        let formatter = dateFormatter(timeZone: .gmt)
        var nights: [Night] = []
        var invalidRows = 0
        for row in rows where row != [""] {
            if let night = night(from: row, formatter: formatter) {
                nights.append(night)
            } else {
                invalidRows += 1
            }
        }
        return Decoded(nights: nights, invalidRows: invalidRows)
    }

    private static func night(from row: [String], formatter: ISO8601DateFormatter) -> Night? {
        guard row.count == columns.count,
              let wakeTime = formatter.date(from: row[0]),
              let bedTime = formatter.date(from: row[1]),
              let latency = Int(row[2]), latencyRange.contains(latency)
        else { return nil }

        // Empty = not rated yet; anything else must be 1–5.
        let energy = Int(row[3]).flatMap(EnergyLevel.init(rawValue:))
        guard energy != nil || row[3].isEmpty else { return nil }

        let minutesInBed = wakeTime.timeIntervalSince(bedTime) / 60
        guard minutesInBed > 0, minutesInBed <= Double(maxMinutesInBed) else { return nil }

        let note = row[4].trimmingCharacters(in: .whitespacesAndNewlines)
        return Night(
            bedTime: bedTime,
            wakeTime: wakeTime,
            latencyMinutes: latency,
            energy: energy,
            note: note.isEmpty ? nil : note
        )
    }

    /// Splits RFC 4180 text into rows of fields. Works on Unicode scalars because Swift
    /// treats "\r\n" as one character.
    private static func records(in text: String) -> [[String]] {
        var scalars = Array(text.unicodeScalars)
        if scalars.first == "\u{FEFF}" { scalars.removeFirst() }

        var rows: [[String]] = []
        var fields: [String] = []
        var field = String.UnicodeScalarView()
        var inQuotes = false
        var index = 0

        func endField() {
            fields.append(String(field))
            field = String.UnicodeScalarView()
        }
        func endRow() {
            endField()
            rows.append(fields)
            fields = []
        }

        while index < scalars.count {
            let scalar = scalars[index]
            if inQuotes {
                if scalar == "\"" {
                    if index + 1 < scalars.count, scalars[index + 1] == "\"" {
                        field.append("\"")
                        index += 1
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(scalar)
                }
            } else {
                switch scalar {
                case "\"": inQuotes = true
                case ",": endField()
                case "\r":
                    if index + 1 < scalars.count, scalars[index + 1] == "\n" { index += 1 }
                    endRow()
                case "\n": endRow()
                default: field.append(scalar)
                }
            }
            index += 1
        }
        if !field.isEmpty || !fields.isEmpty { endRow() }
        return rows
    }

    private static func dateFormatter(timeZone: TimeZone) -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = timeZone
        return formatter
    }
}

extension SleepRecordCSV.Night {
    /// `nil` for a record whose energy is neither unrated nor 1–5.
    init?(record: SleepRecord) {
        let energy = EnergyLevel(rawValue: record.energyLevel)
        guard energy != nil || record.energyLevel == EnergyLevel.unrated else { return nil }
        self.init(
            bedTime: record.bedTime,
            wakeTime: record.wakeTime,
            latencyMinutes: record.sleepLatencyMinutes,
            energy: energy,
            note: record.note
        )
    }
}
