//
//  SleepLogStore.swift
//  Doze
//

import Foundation
import SwiftData

/// Reads and writes the nightly `SleepRecord`s. A night belongs to the day you woke up,
/// because it usually starts the day before.
struct SleepLogStore {
    let context: ModelContext
    var calendar: Calendar = .autoupdatingCurrent

    /// The night whose wake-up time falls on the same day as `day`, if any.
    func record(wokeUpOn day: Date) throws -> SleepRecord? {
        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return nil }
        var descriptor = FetchDescriptor<SleepRecord>(
            predicate: #Predicate { $0.wakeTime >= start && $0.wakeTime < end },
            sortBy: [SortDescriptor(\.wakeTime, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    /// Saves how you felt after the night that ended at `wakeTime`. Updates that day's record
    /// if there is one (keeping the latency it was made with), or creates it.
    @discardableResult
    func saveEnergy(
        _ level: EnergyLevel,
        note: String?,
        bedTime: Date,
        wakeTime: Date,
        latencyMinutes: Int
    ) throws -> SleepRecord {
        let trimmed = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanNote = (trimmed?.isEmpty ?? true) ? nil : trimmed

        let record: SleepRecord
        if let existing = try self.record(wokeUpOn: wakeTime) {
            existing.bedTime = bedTime
            existing.wakeTime = wakeTime
            existing.energyLevel = level.rawValue
            existing.note = cleanNote
            record = existing
        } else {
            record = SleepRecord(
                bedTime: bedTime,
                wakeTime: wakeTime,
                energyLevel: level.rawValue,
                note: cleanNote,
                sleepLatencyMinutes: latencyMinutes
            )
            context.insert(record)
        }
        try context.save()
        return record
    }
}
