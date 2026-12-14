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
    /// Cycle counts the user can pick, in ascending order.
    let availableCycles: [Int]
    let latencyMinutes: Int

    private(set) var selectedCycles: Int = 5
    private(set) var bedTime: Date
    /// `true` while the bedtime tracks the current time ("Now").
    private(set) var followsCurrentTime = true

    @ObservationIgnored private let calculator = SleepCalculator()
    @ObservationIgnored private let timeFormat: Date.FormatStyle

    init(
        now: Date = .now,
        latencyMinutes: Int = 15,
        locale: Locale = .autoupdatingCurrent,
        timeZone: TimeZone = .autoupdatingCurrent
    ) {
        self.bedTime = now
        self.latencyMinutes = latencyMinutes
        self.availableCycles = calculator.userDreamCycles
        var format = Date.FormatStyle(date: .omitted, time: .shortened)
        format.locale = locale
        format.timeZone = timeZone
        self.timeFormat = format
    }

    // MARK: Derived values

    var wakeUpTime: Date {
        let times = calculator.calculateWakeUpTimes(from: bedTime, latencyMinutes: latencyMinutes)
        guard let index = availableCycles.firstIndex(of: selectedCycles), times.indices.contains(index) else {
            return bedTime
        }
        return times[index]
    }

    var wakeUpTimeText: String { wakeUpTime.formatted(timeFormat) }

    var bedTimeText: String { followsCurrentTime ? "Now" : bedTime.formatted(timeFormat) }

    /// Sleep time for the selected cycles, without latency, e.g. "7 h 30 min".
    var estimatedSleepText: String {
        let totalMinutes = selectedCycles * calculator.dreamCycleMinutes
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        return minutes == 0 ? "\(hours) h" : "\(hours) h \(minutes) min"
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

    func setBedTime(_ date: Date) {
        bedTime = date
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
