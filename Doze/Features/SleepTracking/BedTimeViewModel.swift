//
//  BedTimeViewModel.swift
//  Doze
//

import Foundation
import Observation

/// State for the bedtime screen: "if I want to wake up at `wakeUpTime`, when should I
/// go to bed to complete `selectedCycles` cycles?" The inverse of `WakeUpViewModel`.
@Observable
@MainActor
final class BedTimeViewModel {
    /// UserDefaults key for the last picked wake-up time, in minutes after midnight.
    static let wakeUpMinutesKey = "bedTime.wakeUpMinutes"
    /// Wake-up time on first launch: 7:00 AM.
    static let defaultWakeUpMinutes = 7 * 60

    /// Cycle counts the user can pick, in ascending order.
    let availableCycles = Array(0...7)
    /// Minutes to fall asleep: fixed if given at init (tests), otherwise from Settings.
    var latencyMinutes: Int { fixedLatency ?? preferences.latencyMinutes }
    /// The cycles you usually plan, from Settings.
    var planCycles: Int { preferences.planCycles }

    private(set) var selectedCycles: Int
    /// Always the next occurrence of the picked time of day, within (now, now + 24 h].
    private(set) var wakeUpTime: Date
    /// The clock as of the last refresh, to tell whether the bedtime has passed.
    private(set) var now: Date

    @ObservationIgnored private let calculator = SleepCalculator()
    @ObservationIgnored private let fixedLatency: Int?
    private let preferences: SleepPreferences
    @ObservationIgnored private let clock: ClockFormatter
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let defaults: UserDefaults

    init(
        now: Date = .now,
        latencyMinutes: Int? = nil,
        preferences: SleepPreferences? = nil,
        locale: Locale = .autoupdatingCurrent,
        timeZone: TimeZone = .autoupdatingCurrent,
        defaults: UserDefaults = .standard
    ) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        self.calendar = calendar
        self.fixedLatency = latencyMinutes
        self.preferences = preferences ?? .shared
        self.selectedCycles = self.preferences.planCycles
        self.clock = ClockFormatter(locale: locale, timeZone: timeZone)
        self.defaults = defaults
        self.now = now

        let stored = defaults.object(forKey: Self.wakeUpMinutesKey) as? Int
        let minutes = stored ?? Self.defaultWakeUpMinutes
        self.wakeUpTime = Self.nextOccurrence(hour: minutes / 60, minute: minutes % 60, after: now, in: calendar)
    }

    // MARK: Derived values

    var bedTime: Date {
        calculator.bedTime(for: wakeUpTime, cycles: selectedCycles, latencyMinutes: latencyMinutes)
    }

    var bedTimeText: String { clock.text(bedTime) }

    var bedTimeParts: ClockFormatter.TimeParts { clock.parts(bedTime) }

    var wakeUpTimeText: String { clock.text(wakeUpTime) }

    var wakeUpTimeParts: ClockFormatter.TimeParts { clock.parts(wakeUpTime) }

    /// Sleep time for the selected cycles, without latency, e.g. "7 h 30 min".
    var sleepDurationText: String {
        ClockFormatter.duration(minutes: selectedCycles * calculator.dreamCycleMinutes)
    }

    /// What the bell sets here: the alarm at the wake-up time and a reminder at the bedtime.
    var alarmPlan: AlarmPlan {
        AlarmPlan(
            wakeTime: wakeUpTime,
            bedTime: bedTime,
            latencyMinutes: latencyMinutes,
            cycles: selectedCycles,
            includesBedtimeReminder: true
        )
    }

    /// Fill of the cycle arc, from 0 to 1.
    var progress: Double {
        guard let maxCycles = availableCycles.last, maxCycles > 0 else { return 0 }
        return Double(selectedCycles) / Double(maxCycles)
    }

    /// `true` when going to bed now is already too late for the selected cycles.
    var bedTimeHasPassed: Bool { bedTime < now }

    /// The most cycles (at least 1) that still fit before the wake-up time, or `nil` if none does.
    var cyclesThatStillFit: Int? {
        availableCycles
            .filter { $0 > 0 }
            .last { calculator.bedTime(for: wakeUpTime, cycles: $0, latencyMinutes: latencyMinutes) >= now }
    }

    // MARK: Intents

    func select(cycles: Int) {
        guard availableCycles.contains(cycles) else { return }
        selectedCycles = cycles
    }

    /// Sets the wake-up time (tapping the hero time opens a wheel). Only its time of day
    /// counts: it lands on the next occurrence and is remembered for the next launch.
    func setWakeUpTime(_ date: Date, now: Date = .now) {
        self.now = now
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let hour = parts.hour ?? 0
        let minute = parts.minute ?? 0
        wakeUpTime = Self.nextOccurrence(hour: hour, minute: minute, after: now, in: calendar)
        defaults.set(hour * 60 + minute, forKey: Self.wakeUpMinutesKey)
    }

    /// Moves the wake-up time (hidden gesture: swiping the hero time's hour, minutes or AM/PM).
    func shiftWakeUpTime(byMinutes minutes: Int, now: Date = .now) {
        setWakeUpTime(wakeUpTime.addingTimeInterval(TimeInterval(minutes * 60)), now: now)
    }

    /// Keeps the clock current; once the wake-up time is reached it moves to the next day.
    func refresh(now: Date = .now) {
        self.now = now
        guard wakeUpTime <= now else { return }
        let parts = calendar.dateComponents([.hour, .minute], from: wakeUpTime)
        wakeUpTime = Self.nextOccurrence(hour: parts.hour ?? 0, minute: parts.minute ?? 0, after: now, in: calendar)
    }

    private static func nextOccurrence(hour: Int, minute: Int, after now: Date, in calendar: Calendar) -> Date {
        calendar.nextDate(
            after: now,
            matching: DateComponents(hour: hour, minute: minute, second: 0),
            matchingPolicy: .nextTime
        ) ?? now
    }
}
