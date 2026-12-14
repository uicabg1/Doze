//
//  SampleNights.swift
//  Doze
//

#if DEBUG
import Foundation
import SwiftData

/// A realistic, imperfect week of nights for previews and screenshots (DEBUG only).
enum SampleNights: String {
    /// 6 of the last 7 nights (one missing).
    case full
    /// Only the last 3 nights.
    case partial
    /// No nights at all.
    case empty

    /// (days ago, bed hour, bed minute, wake hour, wake minute, energy); bed hours ≥ 18 are the day before.
    private static let week: [(Int, Int, Int, Int, Int, Int)] = [
        (6, 23, 40, 6, 50, 3),
        (5, 23, 5, 7, 0, 4),
        (4, 0, 20, 6, 45, 2),
        (2, 0, 45, 9, 10, 5),
        (1, 23, 30, 7, 20, 4),
        (0, 23, 15, 7, 0, 4),
    ]

    @MainActor
    func insert(into context: ModelContext, now: Date = .now) {
        let nights: [(Int, Int, Int, Int, Int, Int)] = switch self {
        case .full: Self.week
        case .partial: Array(Self.week.suffix(3))
        case .empty: []
        }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        for (ago, bedH, bedM, wakeH, wakeM, energy) in nights {
            guard let day = calendar.date(byAdding: .day, value: -ago, to: today),
                  let bedDay = calendar.date(byAdding: .day, value: bedH >= 18 ? -1 : 0, to: day),
                  let bed = calendar.date(bySettingHour: bedH, minute: bedM, second: 0, of: bedDay),
                  let wake = calendar.date(bySettingHour: wakeH, minute: wakeM, second: 0, of: day) else { continue }
            context.insert(SleepRecord(
                bedTime: bed,
                wakeTime: wake,
                energyLevel: energy,
                note: ago == 0 ? "Woke up once around 3:40, fell back asleep fast." : nil,
                sleepLatencyMinutes: 15
            ))
        }
        try? context.save()
    }
}
#endif
