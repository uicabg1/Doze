//
//  SleepMetrics.swift
//  Doze
//
//  Created by Gadiel Uicab on 24/09/26.
//

import Foundation

    class SleepMetrics {
    /// Average of the rated nights; unrated ones (logged from the alarm) don't count.
    func averageEnergyLevel(records: [SleepRecord]) -> Double {
        let rated = records.filter { $0.energyLevel != EnergyLevel.unrated }
        return rated.isEmpty ? 0.0 : rated.reduce(0.0, { $0 + Double($1.energyLevel) }) / Double(rated.count)
    }
    
    func averageSleepDuration(records: [SleepRecord]) -> Double {
        return records.isEmpty ? 0.0 : records.reduce(0.0, { $0 + $1.durationInHours }) / Double(records.count)
    }
    
    func averageSleepLatency(records: [SleepRecord]) -> Double {
        return records.isEmpty ? 0.0 : records.reduce(0.0, { $0 + Double($1.sleepLatencyMinutes) }) / Double(records.count)
    }
    
    func logForDay(date: Date, in records: [SleepRecord]) -> SleepRecord? {
        return records.first(where: { Calendar.current.isDate($0.bedTime, inSameDayAs: date) })
    }
    
    func allLogs(records: [SleepRecord]) -> [SleepRecord] {
        return records.sorted(by: { $0.bedTime > $1.bedTime} )
    }
}
