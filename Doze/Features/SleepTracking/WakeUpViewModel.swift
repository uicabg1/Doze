//
//  WakeUpViewModel.swift
//  Doze
//

import Foundation
import Observation

/// State for the wake-up screen: "if I go to sleep at `bedTime`, when should I wake up
/// to complete `selectedCycles` cycles?"
@Observable
@MainActor
final class WakeUpViewModel {
    typealias TimeParts = ClockFormatter.TimeParts

    /// Cycle counts the user can pick, in ascending order.
    let availableCycles = Array(0...7)
    /// Minutes to fall asleep: fixed if given at init (tests), otherwise from Settings.
    var latencyMinutes: Int { fixedLatency ?? preferences.latencyMinutes }
    /// The cycles you usually plan, from Settings.
    var planCycles: Int { preferences.planCycles }

    private(set) var selectedCycles: Int
    private(set) var bedTime: Date
    /// `true` while the bedtime tracks the current time ("Now").
    private(set) var followsCurrentTime = true

    @ObservationIgnored private let calculator = SleepCalculator()
    @ObservationIgnored private let fixedLatency: Int?
    private let preferences: SleepPreferences
    @ObservationIgnored private let clock: ClockFormatter

    init(
        now: Date = .now,
        latencyMinutes: Int? = nil,
        preferences: SleepPreferences? = nil,
        locale: Locale = .autoupdatingCurrent,
        timeZone: TimeZone = .autoupdatingCurrent
    ) {
        self.bedTime = now
        self.fixedLatency = latencyMinutes
        self.preferences = preferences ?? .shared
        self.selectedCycles = self.preferences.planCycles
        self.clock = ClockFormatter(locale: locale, timeZone: timeZone)
    }

    // MARK: Derived values

    var wakeUpTime: Date {
        calculator.wakeUpTime(from: bedTime, cycles: selectedCycles, latencyMinutes: latencyMinutes)
    }

    var wakeUpTimeText: String { clock.text(wakeUpTime) }

    var wakeUpTimeParts: TimeParts { clock.parts(wakeUpTime) }

    var bedTimeText: String { followsCurrentTime ? "Now" : clock.text(bedTime) }

    /// Sleep time for the selected cycles, without latency, e.g. "7 h 30 min".
    var estimatedSleepText: String {
        ClockFormatter.duration(minutes: selectedCycles * calculator.dreamCycleMinutes)
    }

    /// What the bell sets here: the alarm at the hero time, without a bedtime reminder
    /// (you're going to bed now, or at the time you picked).
    var alarmPlan: AlarmPlan {
        AlarmPlan(
            wakeTime: wakeUpTime,
            bedTime: bedTime,
            latencyMinutes: latencyMinutes,
            cycles: selectedCycles,
            includesBedtimeReminder: false
        )
    }

    /// Fill of the cycle arc, from 0 to 1.
    var progress: Double {
        guard let maxCycles = availableCycles.last, maxCycles > 0 else { return 0 }
        return Double(selectedCycles) / Double(maxCycles)
    }

    // MARK: Intents

    func select(cycles: Int) {
        guard availableCycles.contains(cycles) else { return }
        selectedCycles = cycles
    }

    /// Moves the bedtime (hidden gesture: swiping the hero time's hour, minutes or AM/PM).
    func shiftBedTime(byMinutes minutes: Int, now: Date = .now) {
        setBedTime(bedTime.addingTimeInterval(TimeInterval(minutes * 60)), now: now)
    }

    /// Sets the bedtime (hidden gesture: tapping the hero time opens a picker).
    /// The result is moved by whole days into [now − 1 h, now + 23 h), so the time of day
    /// always matches what the user picked and never lands in a past night.
    func setBedTime(_ date: Date, now: Date = .now) {
        let day: TimeInterval = 24 * 60 * 60
        let lowerBound = now.addingTimeInterval(-60 * 60)
        var normalized = date
        while normalized < lowerBound { normalized += day }
        while normalized >= lowerBound + day { normalized -= day }
        bedTime = normalized
        followsCurrentTime = false
    }

    func resetToNow(_ now: Date = .now) {
        bedTime = now
        followsCurrentTime = true
    }

    /// Keeps the bedtime in sync with the clock while it follows "Now".
    func refresh(now: Date = .now) {
        guard followsCurrentTime else { return }
        bedTime = now
    }
}
