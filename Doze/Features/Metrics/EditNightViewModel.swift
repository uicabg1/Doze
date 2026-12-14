//
//  EditNightViewModel.swift
//  Doze
//

import Foundation
import Observation

/// State for the "Edit night" sheet: fix the times, the minutes it took to fall asleep,
/// the energy or the note of one night, delete it, or add a night that was never logged.
/// The night stays on its day: only the time of day of each time changes.
@Observable
@MainActor
final class EditNightViewModel {
    enum Problem: Equatable {
        /// More than `maxHoursInBed` between going to bed and waking up.
        case tooLong
        /// Less time in bed than it took to fall asleep.
        case noSleep
    }

    static let maxHoursInBed = 16
    static let latencyRange = 0...90
    static let latencyStep = 5

    /// Start of the day you woke up.
    let day: Date
    private(set) var bedTime: Date
    private(set) var wakeTime: Date
    private(set) var latencyMinutes: Int
    var energy: EnergyLevel?
    var note: String

    @ObservationIgnored private let record: SleepRecord?
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let clock: ClockFormatter
    @ObservationIgnored private let dayFormat: Date.FormatStyle

    init(
        record: SleepRecord?,
        day: Date,
        latencyMinutes: Int? = nil,
        preferences: SleepPreferences? = nil,
        locale: Locale = .autoupdatingCurrent,
        timeZone: TimeZone = .autoupdatingCurrent,
        defaults: UserDefaults = .standard
    ) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        self.calendar = calendar
        self.clock = ClockFormatter(locale: locale, timeZone: timeZone)
        var dayFormat = Date.FormatStyle(date: .omitted, time: .omitted).weekday(.wide).month(.abbreviated).day()
        dayFormat.locale = Locale(identifier: "en_US")
        dayFormat.timeZone = timeZone
        self.dayFormat = dayFormat

        self.record = record
        self.day = calendar.startOfDay(for: day)

        if let record {
            bedTime = record.bedTime
            wakeTime = record.wakeTime
            self.latencyMinutes = record.sleepLatencyMinutes
            energy = EnergyLevel(rawValue: record.energyLevel)
            note = record.note ?? ""
        } else {
            // A night never logged: the remembered wake-up time on that day, your usual plan before it.
            let minutes = defaults.object(forKey: BedTimeViewModel.wakeUpMinutesKey) as? Int
                ?? BedTimeViewModel.defaultWakeUpMinutes
            let wake = calendar.date(byAdding: .minute, value: minutes, to: self.day) ?? self.day
            wakeTime = wake
            let preferences = preferences ?? .shared
            let latency = latencyMinutes ?? preferences.latencyMinutes
            bedTime = SleepCalculator().bedTime(for: wake, cycles: preferences.planCycles, latencyMinutes: latency)
            self.latencyMinutes = latency
            energy = nil
            note = ""
        }
    }

    // MARK: Texts

    var isNew: Bool { record == nil }
    var title: String { isNew ? "Add night" : "Edit night" }
    var dayText: String { "Woke up " + day.formatted(dayFormat) }
    var bedTimeText: String { clock.text(bedTime) }
    var wakeTimeText: String { clock.text(wakeTime) }
    var latencyText: String { ClockFormatter.duration(minutes: latencyMinutes) }

    var minutesAsleep: Int { Int(wakeTime.timeIntervalSince(bedTime) / 60) - latencyMinutes }
    var durationText: String { ClockFormatter.duration(minutes: max(0, minutesAsleep)) }

    // MARK: Validation

    var problem: Problem? {
        if wakeTime.timeIntervalSince(bedTime) > Double(Self.maxHoursInBed * 3600) { return .tooLong }
        if minutesAsleep <= 0 { return .noSleep }
        return nil
    }

    var problemText: String? {
        switch problem {
        case .tooLong: "That's more than \(Self.maxHoursInBed) hours in bed. Check the times."
        case .noSleep: "You woke up before falling asleep. Check the times."
        case nil: nil
        }
    }

    var canSave: Bool { problem == nil && energy != nil }

    // MARK: Intents

    /// Sets when you woke up, keeping the night on its day. The bedtime stays before it.
    func setWakeTime(_ date: Date) {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        wakeTime = calendar.date(bySettingHour: parts.hour ?? 0, minute: parts.minute ?? 0, second: 0, of: day) ?? wakeTime
        setBedTime(bedTime)
    }

    /// Sets when you went to bed: the latest occurrence of that time of day before waking up.
    func setBedTime(_ date: Date) {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let limit = wakeTime.addingTimeInterval(-60)
        let sameDay = calendar.date(bySettingHour: parts.hour ?? 0, minute: parts.minute ?? 0, second: 0, of: limit) ?? limit
        bedTime = sameDay <= limit ? sameDay : (calendar.date(byAdding: .day, value: -1, to: sameDay) ?? sameDay)
    }

    /// Sets the minutes to fall asleep, rounded to 5 and kept between 0 and 90.
    func setLatency(_ minutes: Int) {
        let rounded = Int((Double(minutes) / Double(Self.latencyStep)).rounded()) * Self.latencyStep
        latencyMinutes = min(max(rounded, Self.latencyRange.lowerBound), Self.latencyRange.upperBound)
    }

    func save(store: SleepLogStore) throws {
        guard canSave, let energy else { return }
        try store.saveNight(
            replacing: record,
            bedTime: bedTime,
            wakeTime: wakeTime,
            latencyMinutes: latencyMinutes,
            energy: energy,
            note: note
        )
    }

    func delete(store: SleepLogStore) throws {
        guard let record else { return }
        try store.delete(record)
    }
}
