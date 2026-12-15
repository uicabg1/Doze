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

    /// The nights you woke up from the day of `start` through the day of `end`, oldest first.
    func records(wokeUpFrom start: Date, through end: Date) throws -> [SleepRecord] {
        let lower = calendar.startOfDay(for: start)
        guard let upper = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: end)) else { return [] }
        let descriptor = FetchDescriptor<SleepRecord>(
            predicate: #Predicate { $0.wakeTime >= lower && $0.wakeTime < upper },
            sortBy: [SortDescriptor(\.wakeTime)]
        )
        return try context.fetch(descriptor)
    }

    /// Every night, newest first.
    func allRecords() throws -> [SleepRecord] {
        try context.fetch(FetchDescriptor<SleepRecord>(sortBy: [SortDescriptor(\.wakeTime, order: .reverse)]))
    }

    func delete(_ record: SleepRecord) throws {
        context.delete(record)
        try context.save()
    }

    /// Saves a night edited or added by hand: changes `record` if given, or creates a new one.
    @discardableResult
    func saveNight(
        replacing record: SleepRecord?,
        bedTime: Date,
        wakeTime: Date,
        latencyMinutes: Int,
        energy: EnergyLevel,
        note: String?
    ) throws -> SleepRecord {
        let night: SleepRecord
        if let record {
            record.bedTime = bedTime
            record.wakeTime = wakeTime
            record.sleepLatencyMinutes = latencyMinutes
            record.energyLevel = energy.rawValue
            record.note = Self.clean(note)
            night = record
        } else {
            night = SleepRecord(
                bedTime: bedTime,
                wakeTime: wakeTime,
                energyLevel: energy.rawValue,
                note: Self.clean(note),
                sleepLatencyMinutes: latencyMinutes
            )
            context.insert(night)
        }
        try context.save()
        return night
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
        let cleanNote = Self.clean(note)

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

    /// Logs the night you confirmed from the alarm ("I'm up"). Updates that day's times
    /// if it was already logged (keeping its rating, note and latency), or creates it
    /// unrated so Energy can rate it.
    @discardableResult
    func saveWakeUp(bedTime: Date, wakeTime: Date, latencyMinutes: Int) throws -> SleepRecord {
        let record: SleepRecord
        if let existing = try self.record(wokeUpOn: wakeTime) {
            existing.bedTime = bedTime
            existing.wakeTime = wakeTime
            record = existing
        } else {
            record = SleepRecord(
                bedTime: bedTime,
                wakeTime: wakeTime,
                energyLevel: EnergyLevel.unrated,
                sleepLatencyMinutes: latencyMinutes
            )
            context.insert(record)
        }
        try context.save()
        return record
    }

    struct ImportSummary: Equatable {
        let imported: Int
        /// Rows for a day that already had a night (here or earlier in the file).
        let alreadyHere: Int
    }

    /// Adds the nights from an exported file. A day that already has a night keeps it,
    /// so importing the same file twice changes nothing.
    @discardableResult
    func importNights(_ nights: [SleepRecordCSV.Night]) throws -> ImportSummary {
        var takenDays = Set(try allRecords().map { calendar.startOfDay(for: $0.wakeTime) })
        var imported = 0
        for night in nights {
            guard takenDays.insert(calendar.startOfDay(for: night.wakeTime)).inserted else { continue }
            context.insert(SleepRecord(
                bedTime: night.bedTime,
                wakeTime: night.wakeTime,
                energyLevel: night.energy?.rawValue ?? EnergyLevel.unrated,
                note: Self.clean(night.note),
                sleepLatencyMinutes: night.latencyMinutes
            ))
            imported += 1
        }
        try context.save()
        return ImportSummary(imported: imported, alreadyHere: nights.count - imported)
    }

    func deleteAll() throws {
        // One by one: a batch delete skips records inserted but not saved yet.
        for record in try allRecords() { context.delete(record) }
        try context.save()
    }

    /// A note without spaces around it; blank becomes no note.
    private static func clean(_ note: String?) -> String? {
        let trimmed = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        return (trimmed?.isEmpty ?? true) ? nil : trimmed
    }
}
