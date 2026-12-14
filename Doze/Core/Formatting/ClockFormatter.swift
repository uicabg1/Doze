//
//  ClockFormatter.swift
//  Doze
//

import Foundation

/// Formats the times shown on Wake-up and Bedtime: the hero time split into parts
/// (so each part can be swiped), a short time for subtitles, and sleep durations.
struct ClockFormatter {
    /// A time split so each part can be swiped on its own.
    struct TimeParts: Equatable {
        let hour: String
        let minute: String
        /// AM/PM symbol, or `nil` in 24-hour locales.
        let period: String?
    }

    private let timeFormat: Date.FormatStyle
    private let hourFormatter: DateFormatter
    private let minuteFormatter: DateFormatter
    private let periodFormatter: DateFormatter?

    init(locale: Locale, timeZone: TimeZone) {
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

    /// Short time, e.g. "6:45 AM" or "06:45".
    func text(_ date: Date) -> String {
        date.formatted(timeFormat)
    }

    func parts(_ date: Date) -> TimeParts {
        TimeParts(
            hour: hourFormatter.string(from: date),
            minute: minuteFormatter.string(from: date),
            period: periodFormatter?.string(from: date)
        )
    }

    /// A sleep duration, e.g. "7 h 30 min", "6 h" or "45 min".
    static func duration(minutes totalMinutes: Int) -> String {
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        switch (hours, minutes) {
        case (0, _): return "\(minutes) min"
        case (_, 0): return "\(hours) h"
        default: return "\(hours) h \(minutes) min"
        }
    }
}
