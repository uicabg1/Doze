//
//  EnergyLogViewModel.swift
//  Doze
//

import Foundation
import Observation

/// State for the energy screen: "how do you feel after last night?" Rates the night that
/// ended this morning, with an optional note, and saves it as today's `SleepRecord`.
@Observable
@MainActor
final class EnergyLogViewModel {
    /// What is on screen, compared with what was last saved to tell whether there is a change.
    private struct Entry: Equatable {
        var level: EnergyLevel?
        var note: String
        var bedTime: Date
        var wakeTime: Date
    }

    /// Minutes to fall asleep: fixed if given at init (tests), otherwise from Settings.
    var latencyMinutes: Int { fixedLatency ?? preferences.latencyMinutes }

    var selectedLevel: EnergyLevel? {
        get { entry.level }
        set { entry.level = newValue }
    }

    var note: String {
        get { entry.note }
        set { entry.note = newValue }
    }

    var bedTime: Date { entry.bedTime }
    var wakeTime: Date { entry.wakeTime }

    /// `true` while the night on screen is the app's guess (nothing logged today and the
    /// times untouched), so the screen doesn't present it as a night that happened.
    private(set) var isSuggested = false

    /// Goes up on every successful save, to trigger the success haptic.
    private(set) var saveCount = 0

    private var entry: Entry
    /// Today's record as stored, or `nil` if today has not been saved yet.
    private var saved: Entry?

    @ObservationIgnored private var store: SleepLogStore?
    @ObservationIgnored private let calculator = SleepCalculator()
    @ObservationIgnored private let fixedLatency: Int?
    private let preferences: SleepPreferences
    @ObservationIgnored private let clock: ClockFormatter
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let defaults: UserDefaults

    init(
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
        self.clock = ClockFormatter(locale: locale, timeZone: timeZone)
        self.defaults = defaults
        self.entry = Entry(level: nil, note: "", bedTime: .now, wakeTime: .now)
    }

    // MARK: Derived values

    var bedTimeText: String { clock.text(bedTime) }
    var wakeTimeText: String { clock.text(wakeTime) }

    /// Time asleep: time in bed minus the minutes it took to fall asleep, e.g. "7 h 20 min".
    var sleepDurationText: String {
        let inBed = Int(wakeTime.timeIntervalSince(bedTime) / 60)
        return ClockFormatter.duration(minutes: max(0, inBed - latencyMinutes))
    }

    var canSave: Bool { selectedLevel != nil && entry != saved }

    /// "Save" until today's night has a rating (it may be logged unrated from the alarm),
    /// "Saved" while nothing changed, then "Update".
    var buttonTitle: String {
        guard let saved, saved.level != nil else { return "Save" }
        return entry == saved ? "Saved" : "Update"
    }

    var isSaved: Bool { saved?.level != nil && entry == saved }

    // MARK: Intents

    /// Loads today's night if it was already saved; otherwise proposes a default night.
    func load(store: SleepLogStore, now: Date = .now) {
        self.store = store
        if let record = try? store.record(wokeUpOn: now) {
            let stored = Entry(
                level: EnergyLevel(rawValue: record.energyLevel),
                note: record.note ?? "",
                bedTime: record.bedTime,
                wakeTime: record.wakeTime
            )
            entry = stored
            saved = stored
            isSuggested = false
        } else {
            let wakeTime = defaultWakeTime(now: now)
            entry = Entry(
                level: nil,
                note: "",
                bedTime: calculator.bedTime(for: wakeTime, cycles: preferences.planCycles, latencyMinutes: latencyMinutes),
                wakeTime: wakeTime
            )
            saved = nil
            isSuggested = true
        }
    }

    func select(_ level: EnergyLevel) {
        selectedLevel = level
    }

    /// Sets when you woke up. Only its time of day counts: it lands on the latest
    /// occurrence that is not in the future. The bedtime stays before it.
    func setWakeTime(_ date: Date, now: Date = .now) {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        entry.wakeTime = previousOccurrence(hour: parts.hour ?? 0, minute: parts.minute ?? 0, notAfter: now)
        setBedTime(bedTime)
        isSuggested = false
    }

    /// Sets when you went to bed: the latest occurrence of that time of day before waking up.
    func setBedTime(_ date: Date) {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let justBeforeWaking = wakeTime.addingTimeInterval(-60)
        entry.bedTime = previousOccurrence(hour: parts.hour ?? 0, minute: parts.minute ?? 0, notAfter: justBeforeWaking)
        isSuggested = false
    }

    func save() throws {
        guard let store, let level = selectedLevel else { return }
        try store.saveEnergy(
            level,
            note: note,
            bedTime: bedTime,
            wakeTime: wakeTime,
            latencyMinutes: latencyMinutes
        )
        // Keep the note as typed on screen; only spaces around it are dropped in storage.
        saved = entry
        isSuggested = false
        saveCount += 1
    }

    // MARK: Helpers

    /// The remembered wake-up time (shared with Bedtime) if it already passed today;
    /// otherwise now, rounded down to 5 minutes.
    private func defaultWakeTime(now: Date) -> Date {
        let minutes = defaults.object(forKey: BedTimeViewModel.wakeUpMinutesKey) as? Int
            ?? BedTimeViewModel.defaultWakeUpMinutes
        let today = calendar.startOfDay(for: now)
        if let remembered = calendar.date(byAdding: .minute, value: minutes, to: today), remembered <= now {
            return remembered
        }
        let parts = calendar.dateComponents([.hour, .minute], from: now)
        let rounded = (parts.hour ?? 0) * 60 + ((parts.minute ?? 0) / 5) * 5
        return calendar.date(byAdding: .minute, value: rounded, to: today) ?? now
    }

    private func previousOccurrence(hour: Int, minute: Int, notAfter limit: Date) -> Date {
        let sameDay = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: limit) ?? limit
        if sameDay <= limit { return sameDay }
        return calendar.date(byAdding: .day, value: -1, to: sameDay) ?? sameDay
    }
}
