//
//  NotificationManagerTests.swift
//  DozeTests
//
//  Created by Gadiel Uicab on 29/09/26.
//

import Testing
import Foundation
import UserNotifications
@testable import Doze

/// Scheduling, replacing and confirming the wake-up alarm and the bedtime reminder,
/// against a fake center (no permission dialog, no system state).
@MainActor
struct NotificationManagerTests {
    let utc = TimeZone(identifier: "UTC")!
    let center = FakeNotificationCenter()
    let manager: NotificationManager

    init() {
        manager = NotificationManager(center: center, locale: Locale(identifier: "en_US"), timeZone: utc)
    }

    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        return calendar
    }

    func date(day: Int, hour: Int, minute: Int = 0, second: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute, second: second))!
    }

    func plan(bedtimeReminder: Bool = false, wakeSecond: Int = 0) -> AlarmPlan {
        AlarmPlan(
            wakeTime: date(day: 15, hour: 7, minute: 0, second: wakeSecond),
            bedTime: date(day: 14, hour: 23, minute: 15),
            latencyMinutes: 15,
            cycles: 5,
            includesBedtimeReminder: bedtimeReminder
        )
    }

    func normalized(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{202F}", with: " ")
    }

    // MARK: Category

    @Test("The wake-up category has an \"I'm up\" button that opens the app")
    func registersCategory() throws {
        let category = try #require(center.categories.first { $0.identifier == NotificationManager.wakeUpCategory })
        let action = try #require(category.actions.first)
        #expect(action.identifier == NotificationManager.confirmAction)
        #expect(action.title == "I'm up")
        #expect(action.options.contains(.foreground))
    }

    // MARK: Scheduling

    @Test("The alarm rings at the wake-up time and again 5 and 10 minutes later")
    func schedulesAlarmAndRepeats() async throws {
        try await manager.schedule(plan(), now: date(day: 14, hour: 23))

        let fireDates = NotificationManager.wakeUpIdentifiers.map { center.fireDate(of: $0, calendar: calendar) }
        #expect(fireDates == [date(day: 15, hour: 7), date(day: 15, hour: 7, minute: 5), date(day: 15, hour: 7, minute: 10)])
        for identifier in NotificationManager.wakeUpIdentifiers {
            #expect(center.request(identifier)?.content.categoryIdentifier == NotificationManager.wakeUpCategory)
        }
    }

    @Test("The alarm rings on the minute shown, without the seconds of \"now\"")
    func dropsSeconds() async throws {
        try await manager.schedule(plan(wakeSecond: 42), now: date(day: 14, hour: 23))
        #expect(center.fireDate(of: NotificationManager.wakeUpIdentifiers[0], calendar: calendar) == date(day: 15, hour: 7))
    }

    @Test("The alarm speaks in Doze's voice and names the cycles")
    func alarmCopy() async throws {
        try await manager.schedule(plan(), now: date(day: 14, hour: 23))
        let first = try #require(center.request(NotificationManager.wakeUpIdentifiers[0])?.content)
        #expect(first.title == "Good morning")
        #expect(first.body == "5 cycles done. Tap “I'm up” once you're out of bed.")
        let repeated = try #require(center.request(NotificationManager.wakeUpIdentifiers[1])?.content)
        #expect(repeated.title == "Still in bed?")
    }

    @Test("The alarm carries the bedtime and the latency, to log the night")
    func alarmPayload() async throws {
        try await manager.schedule(plan(), now: date(day: 14, hour: 23))
        let info = try #require(center.request(NotificationManager.wakeUpIdentifiers[0])?.content.userInfo)
        let confirmation = NotificationManager.confirmation(
            actionIdentifier: NotificationManager.confirmAction,
            requestIdentifier: NotificationManager.wakeUpIdentifiers[0],
            userInfo: info,
            at: date(day: 15, hour: 7, minute: 3)
        )
        #expect(confirmation == WakeUpConfirmation(
            bedTime: date(day: 14, hour: 23, minute: 15),
            wakeTime: date(day: 15, hour: 7, minute: 3),
            latencyMinutes: 15
        ))
    }

    @Test("Without a bedtime reminder only the alarm is scheduled")
    func noReminderByDefault() async throws {
        try await manager.schedule(plan(), now: date(day: 14, hour: 22))
        #expect(center.request(NotificationManager.bedtimeReminderIdentifier) == nil)
        #expect(center.pending.count == 3)
    }

    @Test("The bedtime reminder comes at the bedtime, saying when you'll wake up")
    func schedulesBedtimeReminder() async throws {
        try await manager.schedule(plan(bedtimeReminder: true), now: date(day: 14, hour: 22))

        let identifier = NotificationManager.bedtimeReminderIdentifier
        #expect(center.fireDate(of: identifier, calendar: calendar) == date(day: 14, hour: 23, minute: 15))
        let content = try #require(center.request(identifier)?.content)
        #expect(content.title == "Time to wind down")
        #expect(normalized(content.body) == "Bed now gets you 5 cycles by 7:00 AM.")
        #expect(content.categoryIdentifier.isEmpty)
    }

    @Test("A bedtime that already passed gets no reminder, but the alarm is still set")
    func skipsPastReminder() async throws {
        try await manager.schedule(plan(bedtimeReminder: true), now: date(day: 14, hour: 23, minute: 30))
        #expect(center.request(NotificationManager.bedtimeReminderIdentifier) == nil)
        #expect(center.pending.count == 3)
    }

    @Test("Scheduling again replaces the previous alarm: there is only one")
    func replacesPreviousAlarm() async throws {
        try await manager.schedule(plan(bedtimeReminder: true), now: date(day: 14, hour: 22))
        let later = AlarmPlan(
            wakeTime: date(day: 15, hour: 8), bedTime: date(day: 15, hour: 0, minute: 15),
            latencyMinutes: 15, cycles: 5, includesBedtimeReminder: false
        )
        try await manager.schedule(later, now: date(day: 14, hour: 22))

        #expect(center.pending.count == 3)
        #expect(center.fireDate(of: NotificationManager.wakeUpIdentifiers[0], calendar: calendar) == date(day: 15, hour: 8))
        #expect(center.request(NotificationManager.bedtimeReminderIdentifier) == nil)
    }

    @Test("Cancelling removes the pending and the delivered notifications")
    func cancelsEverything() async throws {
        try await manager.schedule(plan(bedtimeReminder: true), now: date(day: 14, hour: 22))
        manager.cancelAll()
        #expect(center.pending.isEmpty)
        #expect(Set(center.removedDelivered) == Set(NotificationManager.allIdentifiers))
    }

    // MARK: Confirmation

    @Test("\"I'm up\" or tapping the alarm confirms; dismissing it or tapping the reminder doesn't")
    func whatConfirms() async throws {
        try await manager.schedule(plan(), now: date(day: 14, hour: 23))
        let info = try #require(center.request(NotificationManager.wakeUpIdentifiers[1])?.content.userInfo)
        let alarm = NotificationManager.wakeUpIdentifiers[1]
        let now = date(day: 15, hour: 7, minute: 6)

        #expect(NotificationManager.confirmation(actionIdentifier: NotificationManager.confirmAction, requestIdentifier: alarm, userInfo: info, at: now) != nil)
        #expect(NotificationManager.confirmation(actionIdentifier: UNNotificationDefaultActionIdentifier, requestIdentifier: alarm, userInfo: info, at: now) != nil)
        #expect(NotificationManager.confirmation(actionIdentifier: UNNotificationDismissActionIdentifier, requestIdentifier: alarm, userInfo: info, at: now) == nil)
        #expect(NotificationManager.confirmation(actionIdentifier: UNNotificationDefaultActionIdentifier, requestIdentifier: NotificationManager.bedtimeReminderIdentifier, userInfo: info, at: now) == nil)
        #expect(NotificationManager.confirmation(actionIdentifier: NotificationManager.confirmAction, requestIdentifier: alarm, userInfo: [:], at: now) == nil)
    }

    @Test("Confirming cancels the repeats still to come and hands over the night")
    func confirmingCancelsRepeats() async throws {
        try await manager.schedule(plan(), now: date(day: 14, hour: 23))
        var received: WakeUpConfirmation?
        manager.onWakeUpConfirmed = { received = $0 }

        let confirmation = WakeUpConfirmation(bedTime: date(day: 14, hour: 23, minute: 15), wakeTime: date(day: 15, hour: 7, minute: 2), latencyMinutes: 15)
        manager.handle(confirmation)

        #expect(received == confirmation)
        #expect(center.pending.isEmpty)
        #expect(Set(center.removedDelivered).isSuperset(of: NotificationManager.wakeUpIdentifiers))
    }

    // MARK: Permission

    @Test("Asking for permission reports what the user answered")
    func asksPermission() async {
        center.status = .notDetermined
        center.grantsPermission = false
        #expect(await manager.requestAuthorization() == false)
        #expect(await manager.authorizationStatus() == .denied)
    }
}
