//
//  NotificationManager.swift
//  Doze
//
//  Created by Gadiel Uicab on 27/09/26.
//

import Foundation
import UserNotifications

/// What `NotificationManager` needs from `UNUserNotificationCenter`, so tests can use a
/// fake one (no permission dialog, no system state).
protocol NotificationScheduling: AnyObject {
    var delegate: (any UNUserNotificationCenterDelegate)? { get set }
    func authorizationStatus() async -> UNAuthorizationStatus
    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool
    func add(_ request: UNNotificationRequest) async throws
    func removePendingNotificationRequests(withIdentifiers identifiers: [String])
    func removeDeliveredNotifications(withIdentifiers identifiers: [String])
    func setNotificationCategories(_ categories: Set<UNNotificationCategory>)
}

extension UNUserNotificationCenter: NotificationScheduling {
    func authorizationStatus() async -> UNAuthorizationStatus {
        await notificationSettings().authorizationStatus
    }
}

/// Schedules the wake-up alarm (and its two repeats) and the bedtime reminder as local
/// notifications (ADR-004, ADR-006), and turns "I'm up" into the night to log.
final class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    static let wakeUpCategory = "WAKE_UP_CATEGORY"
    static let confirmAction = "IM_UP_ACTION"
    /// The alarm and its repeats, in the order they ring.
    static let wakeUpIdentifiers = ["WAKE_UP_ALARM", "WAKE_UP_ALARM_2", "WAKE_UP_ALARM_3"]
    static let bedtimeReminderIdentifier = "BEDTIME_REMINDER"
    static let allIdentifiers = wakeUpIdentifiers + [bedtimeReminderIdentifier]
    /// Minutes after the wake-up time at which each alarm rings.
    static let repeatOffsets = [0, 5, 10]

    private enum PayloadKey {
        static let bedTime = "bedTime"
        static let latency = "sleepLatencyMinutes"
    }

    /// Called on the main actor when you confirm you're up.
    var onWakeUpConfirmed: ((WakeUpConfirmation) -> Void)?

    private let center: any NotificationScheduling
    private let clock: ClockFormatter
    private let calendar: Calendar

    init(
        center: any NotificationScheduling = UNUserNotificationCenter.current(),
        locale: Locale = .autoupdatingCurrent,
        timeZone: TimeZone = .autoupdatingCurrent
    ) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        self.calendar = calendar
        self.center = center
        self.clock = ClockFormatter(locale: locale, timeZone: timeZone)
        super.init()
        let imUp = UNNotificationAction(identifier: Self.confirmAction, title: "I'm up", options: .foreground)
        center.setNotificationCategories([
            UNNotificationCategory(identifier: Self.wakeUpCategory, actions: [imUp], intentIdentifiers: [], options: [])
        ])
    }

    /// Receives the answers to notifications. Call it while the app launches, before
    /// the system delivers the response that launched it.
    func becomeDelegate() {
        center.delegate = self
    }

    // MARK: Permission

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.authorizationStatus()
    }

    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    // MARK: Scheduling

    /// Replaces any alarm with `plan`: the alarm at its wake-up minute plus two repeats,
    /// and, if asked for and still ahead, the reminder at the bedtime.
    func schedule(_ plan: AlarmPlan, now: Date = .now) async throws {
        cancelAll()
        let wakeMinute = AlarmPlan.minute(of: plan.wakeTime)
        let payload: [String: Any] = [
            PayloadKey.bedTime: plan.bedTime.timeIntervalSinceReferenceDate,
            PayloadKey.latency: plan.latencyMinutes
        ]

        for (index, identifier) in Self.wakeUpIdentifiers.enumerated() {
            let content = UNMutableNotificationContent()
            content.title = index == 0 ? "Good morning" : "Still in bed?"
            content.body = index == 0
                ? "\(Self.cycles(plan.cycles)) done. Tap “I'm up” once you're out of bed."
                : "Tap “I'm up” and your night is logged."
            content.sound = .default
            content.categoryIdentifier = Self.wakeUpCategory
            content.userInfo = payload
            let fireDate = wakeMinute.addingTimeInterval(TimeInterval(Self.repeatOffsets[index] * 60))
            try await center.add(request(identifier, content: content, at: fireDate))
        }

        let bedMinute = AlarmPlan.minute(of: plan.bedTime)
        if plan.includesBedtimeReminder, bedMinute > now {
            let content = UNMutableNotificationContent()
            content.title = "Time to wind down"
            content.body = "Bed now gets you \(Self.cycles(plan.cycles)) by \(clock.text(plan.wakeTime))."
            content.sound = .default
            try await center.add(request(Self.bedtimeReminderIdentifier, content: content, at: bedMinute))
        }
    }

    /// Removes the alarm, its repeats and the reminder, pending or already delivered.
    func cancelAll() {
        center.removePendingNotificationRequests(withIdentifiers: Self.allIdentifiers)
        center.removeDeliveredNotifications(withIdentifiers: Self.allIdentifiers)
    }

    private func request(_ identifier: String, content: UNNotificationContent, at date: Date) -> UNNotificationRequest {
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        return UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
    }

    private static func cycles(_ count: Int) -> String {
        count == 1 ? "1 cycle" : "\(count) cycles"
    }

    // MARK: Confirmation

    /// The night to log, if this answer means you're up: "I'm up", or tapping one of the
    /// alarms. Dismissing it, or tapping the bedtime reminder, isn't.
    nonisolated static func confirmation(
        actionIdentifier: String,
        requestIdentifier: String,
        userInfo: [AnyHashable: Any],
        at now: Date
    ) -> WakeUpConfirmation? {
        guard wakeUpIdentifiers.contains(requestIdentifier),
              actionIdentifier == confirmAction || actionIdentifier == UNNotificationDefaultActionIdentifier,
              let bedTime = userInfo[PayloadKey.bedTime] as? TimeInterval,
              let latency = userInfo[PayloadKey.latency] as? Int
        else { return nil }
        return WakeUpConfirmation(
            bedTime: Date(timeIntervalSinceReferenceDate: bedTime),
            wakeTime: now,
            latencyMinutes: latency
        )
    }

    /// You're up: the repeats still to come are cancelled and the night is handed over.
    func handle(_ confirmation: WakeUpConfirmation) {
        center.removePendingNotificationRequests(withIdentifiers: Self.wakeUpIdentifiers)
        center.removeDeliveredNotifications(withIdentifiers: Self.wakeUpIdentifiers)
        onWakeUpConfirmed?(confirmation)
    }

    // MARK: UNUserNotificationCenterDelegate

    // The completion-handler versions, finished on the main thread: with the async ones
    // UIKit finishes the response off the main thread and aborts the app (seen on
    // "I'm up" with the app in the background).

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let confirmation = Self.confirmation(
            actionIdentifier: response.actionIdentifier,
            requestIdentifier: response.notification.request.identifier,
            userInfo: response.notification.request.content.userInfo,
            at: .now
        )
        nonisolated(unsafe) let finish = completionHandler
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                if let confirmation { self.handle(confirmation) }
            }
            finish()
        }
    }

    /// Shows the alarm and the reminder even while Doze is open.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }
}
