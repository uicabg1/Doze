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
    /// The hero time split so each part can be swiped on its own.
    struct TimeParts: Equatable {
        let hour: String
        let minute: String
        /// AM/PM symbol, or `nil` in 24-hour locales.
        let period: String?
    }

    /// Cycle counts the user can pick, in ascending order.
    let availableCycles = Array(0...7)
    let latencyMinutes: Int

    private(set) var selectedCycles: Int = 5
    private(set) var bedTime: Date
    /// `true` while the bedtime tracks the current time ("Now").
    private(set) var followsCurrentTime = true

    @ObservationIgnored private let calculator = SleepCalculator()
    @ObservationIgnored private let timeFormat: Date.FormatStyle
    @ObservationIgnored private let hourFormatter: DateFormatter
    @ObservationIgnored private let minuteFormatter: DateFormatter
    @ObservationIgnored private let periodFormatter: DateFormatter?

    init(
        now: Date = .now,
        latencyMinutes: Int = 15,
        locale: Locale = .autoupdatingCurrent,
        timeZone: TimeZone = .autoupdatingCurrent
    ) {
        self.bedTime = now
        self.latencyMinutes = latencyMinutes

        var format = Date.FormatStyle(date: .omitted, time: .shortened)
        format.locale = locale
        format.timeZone = timeZone
        self.timeFormat = format

        // "j" resolves to the locale's preferred hour format; it contains "a" in 12-hour locales.
        let usesTwelveHours = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: locale)?.contains("a") ?? false
        func formatter(_ pattern: String) -> DateFormatter {
            let formatter = DateFormatter()
            formatter.locale = locale
            formatter.timeZone = timeZone
            formatter.dateFormat = pattern
            return formatter
        }
        self.hourFormatter = formatter(usesTwelveHours ? "h" : "HH")
        self.minuteFormatter = formatter("mm")
        self.periodFormatter = usesTwelveHours ? formatter("a") : nil
    }

    // MARK: Derived values

    var wakeUpTime: Date {
        calculator.wakeUpTime(from: bedTime, cycles: selectedCycles, latencyMinutes: latencyMinutes)
    }

    var wakeUpTimeText: String { wakeUpTime.formatted(timeFormat) }

    var wakeUpTimeParts: TimeParts {
        TimeParts(
            hour: hourFormatter.string(from: wakeUpTime),
            minute: minuteFormatter.string(from: wakeUpTime),
            period: periodFormatter?.string(from: wakeUpTime)
        )
    }

    var bedTimeText: String { followsCurrentTime ? "Now" : bedTime.formatted(timeFormat) }

    /// Sleep time for the selected cycles, without latency, e.g. "7 h 30 min".
    var estimatedSleepText: String {
        let totalMinutes = selectedCycles * calculator.dreamCycleMinutes
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        switch (hours, minutes) {
        case (0, _): return "\(minutes) min"
        case (_, 0): return "\(hours) h"
        default: return "\(hours) h \(minutes) min"
        }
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
