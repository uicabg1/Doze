//
//  LogsViewModel.swift
//  Doze
//

import Foundation
import Observation

/// State for the logs screen: the last 7 nights (with gaps), their averages, the night
/// the hero shows when you touch a bar, and the whole history grouped by month.
@Observable
@MainActor
final class LogsViewModel {
    /// One day of the week, and the night that ended on it if it was logged.
    struct Night: Identifiable, Equatable {
        /// Start of the day you woke up.
        let day: Date
        let record: SleepRecord?
        var id: Date { day }
    }

    struct Month: Identifiable {
        let title: String
        /// Logged nights only, newest first.
        let nights: [Night]
        var id: String { title }
    }

    /// The plan the chart compares against: your usual cycles, from Settings.
    var planCycles: Int { preferences.planCycles }

    /// The 7 days ending today, oldest first.
    private(set) var week: [Night] = []
    private(set) var history: [Month] = []
    /// The night the hero shows; `nil` = the week's average.
    private(set) var selectedDay: Date?

    private let preferences: SleepPreferences
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let clock: ClockFormatter
    @ObservationIgnored private let calculator = SleepCalculator()
    @ObservationIgnored private let metrics = SleepMetrics()
    @ObservationIgnored private let dayFormat: Date.FormatStyle
    @ObservationIgnored private let monthFormat: Date.FormatStyle

    init(
        preferences: SleepPreferences? = nil,
        locale: Locale = .autoupdatingCurrent,
        timeZone: TimeZone = .autoupdatingCurrent
    ) {
        self.preferences = preferences ?? .shared
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        self.calendar = calendar
        self.clock = ClockFormatter(locale: locale, timeZone: timeZone)

        // Day and month names follow the UI language (English); times follow the device.
        var dayFormat = Date.FormatStyle(date: .omitted, time: .omitted).weekday(.abbreviated).day()
        dayFormat.locale = Locale(identifier: "en_US")
        dayFormat.timeZone = timeZone
        self.dayFormat = dayFormat
        var monthFormat = Date.FormatStyle(date: .omitted, time: .omitted).month(.wide).year()
        monthFormat.locale = Locale(identifier: "en_US")
        monthFormat.timeZone = timeZone
        self.monthFormat = monthFormat
    }

    // MARK: Loading

    func load(store: SleepLogStore, now: Date = .now) {
        let today = calendar.startOfDay(for: now)
        let days = (-6...0).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        let all = (try? store.allRecords()) ?? []

        week = days.map { day in
            Night(day: day, record: all.first { calendar.isDate($0.wakeTime, inSameDayAs: day) })
        }

        var months: [Month] = []
        for record in all {
            let title = record.wakeTime.formatted(monthFormat)
            let night = Night(day: calendar.startOfDay(for: record.wakeTime), record: record)
            if let last = months.last, last.title == title {
                months[months.count - 1] = Month(title: title, nights: last.nights + [night])
            } else {
                months.append(Month(title: title, nights: [night]))
            }
        }
        history = months

        if let selectedDay, !days.contains(selectedDay) { self.selectedDay = nil }
    }

    // MARK: Selection

    /// Selects the day that contains `date`, if it is in the week.
    func select(_ date: Date) {
        let day = calendar.startOfDay(for: date)
        guard week.contains(where: { $0.day == day }) else { return }
        selectedDay = day
    }

    func showWeek() {
        selectedDay = nil
    }

    var selectedNight: Night? {
        guard let selectedDay else { return nil }
        return week.first { $0.day == selectedDay }
    }

    var isSelectedNightMissing: Bool { selectedNight != nil && selectedNight?.record == nil }

    // MARK: Week summary

    private var loggedRecords: [SleepRecord] { week.compactMap(\.record) }

    var hasNights: Bool { !history.isEmpty }
    var loggedCount: Int { loggedRecords.count }

    /// Average time asleep over the logged nights of the week, in minutes.
    var averageMinutes: Int? {
        guard !loggedRecords.isEmpty else { return nil }
        return Int((metrics.averageSleepDuration(records: loggedRecords) * 60).rounded())
    }

    /// Average energy of the week's rated nights, or `nil` while none is rated.
    var averageEnergy: Double? {
        guard loggedRecords.contains(where: { $0.energyLevel != EnergyLevel.unrated }) else { return nil }
        return metrics.averageEnergyLevel(records: loggedRecords)
    }

    var averageEnergyText: String {
        (averageEnergy ?? 0).formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "en_US")))
    }

    var averageEnergyLevel: EnergyLevel? {
        averageEnergy.flatMap { EnergyLevel(rawValue: Int($0.rounded())) }
    }

    var weekSubtitle: String {
        switch loggedCount {
        case 0: "Tap a day to add it"
        case week.count: "average a night · plan \(planCycles) cycles (\(planDurationText))"
        case 1: "average of 1 night · plan \(planCycles) cycles"
        default: "average of \(loggedCount) nights · plan \(planCycles) cycles"
        }
    }

    var planHours: Double { calculator.estimatedSleep(cycles: planCycles) }
    private var planDurationText: String { ClockFormatter.duration(minutes: Int(planHours * 60)) }

    // MARK: Hero

    var heroLabel: String {
        guard let selectedDay else { return "LAST 7 NIGHTS" }
        return dayText(selectedDay).uppercased()
    }

    /// Minutes the hero shows: the selected night's, or the week's average. `nil` when there is none.
    var heroMinutes: Int? {
        if let selectedNight {
            return selectedNight.record.map(minutesAsleep)
        }
        return averageMinutes
    }

    // MARK: Night details

    func minutesAsleep(_ record: SleepRecord) -> Int {
        Int((record.durationInHours * 60).rounded())
    }

    /// Whole 90-minute cycles slept.
    func cycles(of record: SleepRecord) -> Int {
        Int(calculator.calculateCompletedCycles(
            bedTime: record.bedTime,
            wakeTime: record.wakeTime,
            latencyMinutes: record.sleepLatencyMinutes
        ).rounded(.down))
    }

    /// "Sat 12"
    func dayText(_ day: Date) -> String { day.formatted(dayFormat) }

    func timeText(_ date: Date) -> String { clock.text(date) }

    func durationText(of record: SleepRecord) -> String {
        ClockFormatter.duration(minutes: max(0, minutesAsleep(record)))
    }

    /// The newest day of the week (today, as of the last load).
    var today: Date? { week.last?.day }
}
