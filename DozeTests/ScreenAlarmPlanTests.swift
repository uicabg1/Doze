//
//  ScreenAlarmPlanTests.swift
//  DozeTests
//

import Testing
import Foundation
@testable import Doze

/// What the bell on each screen schedules.
@MainActor
struct ScreenAlarmPlanTests {
    let utc = TimeZone(identifier: "UTC")!
    let locale = Locale(identifier: "en_US")

    func date(day: Int = 14, hour: Int, minute: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    @Test("Wake-up schedules only the alarm, at the hero time, from the chosen bedtime")
    func wakeUpPlan() {
        let viewModel = WakeUpViewModel(now: date(hour: 23), latencyMinutes: 15, locale: locale, timeZone: utc)
        let plan = viewModel.alarmPlan

        #expect(plan.wakeTime == viewModel.wakeUpTime)
        #expect(plan.bedTime == date(hour: 23))
        #expect(plan.latencyMinutes == 15)
        #expect(plan.cycles == 5)
        #expect(!plan.includesBedtimeReminder)
    }

    @Test("Bedtime schedules the alarm and the reminder to go to bed")
    func bedTimePlan() {
        let suite = "ScreenAlarmPlanTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let viewModel = BedTimeViewModel(now: date(hour: 21), latencyMinutes: 15, locale: locale, timeZone: utc, defaults: defaults)
        let plan = viewModel.alarmPlan

        #expect(plan.wakeTime == date(day: 15, hour: 7))
        #expect(plan.bedTime == date(hour: 23, minute: 15))
        #expect(plan.cycles == 5)
        #expect(plan.includesBedtimeReminder)
    }
}
