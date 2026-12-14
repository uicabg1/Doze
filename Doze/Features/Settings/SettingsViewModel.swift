//
//  SettingsViewModel.swift
//  Doze
//

import Foundation
import Observation

/// State for Settings: how long you take to fall asleep (the hero), your usual plan,
/// and your nights as data you own: export, import and delete.
@Observable
@MainActor
final class SettingsViewModel {
    enum ExportRange: CaseIterable {
        case last30Nights
        case allNights

        var title: String {
            switch self {
            case .last30Nights: "Last 30 nights"
            case .allNights: "All nights"
            }
        }
    }

    let preferences: SleepPreferences

    private(set) var nightCount = 0
    private(set) var firstWakeTime: Date?
    private(set) var cyclesCompleted = 0
    /// Today, as of the last load.
    private(set) var now: Date = .now

    @ObservationIgnored private var store: SleepLogStore?
    @ObservationIgnored private let calculator = SleepCalculator()
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let timeZone: TimeZone
    @ObservationIgnored private let dayFormat: Date.FormatStyle

    init(preferences: SleepPreferences? = nil, timeZone: TimeZone = .autoupdatingCurrent) {
        self.preferences = preferences ?? .shared
        self.timeZone = timeZone
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        self.calendar = calendar
        var dayFormat = Date.FormatStyle(date: .omitted, time: .omitted).month(.abbreviated).day()
        dayFormat.locale = Locale(identifier: "en_US")
        dayFormat.timeZone = timeZone
        self.dayFormat = dayFormat
    }

    func load(store: SleepLogStore, now: Date = .now) {
        self.store = store
        self.now = now
        let records = (try? store.allRecords()) ?? []
        nightCount = records.count
        firstWakeTime = records.last?.wakeTime
        cyclesCompleted = records.reduce(0) { total, record in
            total + Int(calculator.calculateCompletedCycles(
                bedTime: record.bedTime,
                wakeTime: record.wakeTime,
                latencyMinutes: record.sleepLatencyMinutes
            ).rounded(.down))
        }
    }

    // MARK: Your night

    var latencyMinutes: Int { preferences.latencyMinutes }

    /// Hidden gesture: swiping the hero number, one step = 5 min.
    func shiftLatency(bySteps steps: Int) {
        preferences.latencyMinutes += steps * SleepPreferences.latencyStep
    }

    func setLatency(_ minutes: Int) {
        preferences.latencyMinutes = minutes
    }

    var planCycles: Int { preferences.planCycles }
    var canDecreasePlan: Bool { planCycles > SleepPreferences.planRange.lowerBound }
    var canIncreasePlan: Bool { planCycles < SleepPreferences.planRange.upperBound }

    func changePlan(by cycles: Int) {
        preferences.planCycles += cycles
    }

    /// "5 cycles · 7 h 30 min of sleep"
    var planText: String {
        "\(planCycles) cycles · \(ClockFormatter.duration(minutes: planCycles * calculator.dreamCycleMinutes)) of sleep"
    }

    // MARK: Your data

    var hasNights: Bool { nightCount > 0 }

    /// "42 nights · only on this iPhone"
    var storageText: String {
        hasNights ? "\(Self.nights(nightCount)) · only on this iPhone" : "No nights yet"
    }

    /// Hidden detail on About: "Since Dec 3 · 128 cycles completed".
    var sinceText: String? {
        guard let firstWakeTime else { return nil }
        let cycles = cyclesCompleted == 1 ? "1 cycle" : "\(cyclesCompleted) cycles"
        return "Since \(firstWakeTime.formatted(dayFormat)) · \(cycles) completed"
    }

    /// "Doze nights 2026-12-14", without the extension.
    var exportFilename: String {
        let parts = calendar.dateComponents([.year, .month, .day], from: now)
        return String(format: "Doze nights %04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    func exportCSV(range: ExportRange) throws -> String {
        guard let store else { return SleepRecordCSV.encode([], timeZone: timeZone) }
        let records: [SleepRecord]
        switch range {
        case .allNights:
            records = try store.allRecords()
        case .last30Nights:
            let start = calendar.date(byAdding: .day, value: -29, to: now) ?? now
            records = try store.records(wokeUpFrom: start, through: now)
        }
        return SleepRecordCSV.encode(records.compactMap(SleepRecordCSV.Night.init(record:)), timeZone: timeZone)
    }

    /// Imports an exported file and says what happened, e.g. "Imported 30 nights · 12 already here".
    func importCSV(_ text: String) throws -> String {
        let decoded = try SleepRecordCSV.decode(text)
        guard let store else { return "" }
        let summary = try store.importNights(decoded.nights)
        load(store: store, now: now)

        var parts: [String] = []
        if summary.imported > 0 {
            parts.append("Imported \(Self.nights(summary.imported))")
            if summary.alreadyHere > 0 { parts.append("\(summary.alreadyHere) already here") }
        } else if summary.alreadyHere > 0 {
            parts.append(summary.alreadyHere == 1 ? "All 1 night was already here" : "All \(summary.alreadyHere) nights were already here")
        } else {
            parts.append("No nights to import")
        }
        if decoded.invalidRows > 0 {
            parts.append(decoded.invalidRows == 1 ? "1 row skipped" : "\(decoded.invalidRows) rows skipped")
        }
        return parts.joined(separator: " · ")
    }

    func deleteAll() throws {
        guard let store else { return }
        try store.deleteAll()
        load(store: store, now: now)
    }

    private static func nights(_ count: Int) -> String {
        count == 1 ? "1 night" : "\(count) nights"
    }
}
