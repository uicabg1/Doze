//
//  AlarmPlan.swift
//  Doze
//

import Foundation

/// The night an alarm is set for: when it rings, the bedtime it was planned from, and
/// whether a reminder to go to bed comes first (Bedtime sets one, Wake-up doesn't).
nonisolated struct AlarmPlan: Codable, Equatable, Sendable {
    var wakeTime: Date
    var bedTime: Date
    var latencyMinutes: Int
    var cycles: Int
    var includesBedtimeReminder: Bool

    /// Wake-up times differ in seconds while Wake-up follows the clock; the alarm only
    /// cares about the minute shown.
    func ringsAtSameMinute(as other: AlarmPlan) -> Bool {
        Self.minute(of: wakeTime) == Self.minute(of: other.wakeTime)
    }

    static func minute(of date: Date) -> Date {
        Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / 60).rounded(.down) * 60)
    }
}

/// "I'm up" on the alarm: the night to log, ending when you confirmed.
nonisolated struct WakeUpConfirmation: Equatable, Sendable {
    let bedTime: Date
    let wakeTime: Date
    let latencyMinutes: Int
}
