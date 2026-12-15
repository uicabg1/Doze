//
//  FakeNotificationCenter.swift
//  DozeTests
//

import Foundation
import UserNotifications
@testable import Doze

/// In-memory stand-in for `UNUserNotificationCenter`: no permission dialog, no system state.
@MainActor
final class FakeNotificationCenter: NotificationScheduling {
    var status: UNAuthorizationStatus = .authorized
    /// What the user answers when asked for permission.
    var grantsPermission = true
    var failsToAdd = false

    weak var delegate: (any UNUserNotificationCenterDelegate)?

    private(set) var pending: [UNNotificationRequest] = []
    private(set) var categories: Set<UNNotificationCategory> = []
    private(set) var authorizationRequests = 0
    private(set) var addCount = 0
    private(set) var removedDelivered: [String] = []

    func authorizationStatus() async -> UNAuthorizationStatus { status }

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool {
        authorizationRequests += 1
        status = grantsPermission ? .authorized : .denied
        return grantsPermission
    }

    func add(_ request: UNNotificationRequest) async throws {
        if failsToAdd { throw CocoaError(.featureUnsupported) }
        addCount += 1
        pending.removeAll { $0.identifier == request.identifier }
        pending.append(request)
    }

    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        pending.removeAll { identifiers.contains($0.identifier) }
    }

    func removeDeliveredNotifications(withIdentifiers identifiers: [String]) {
        removedDelivered += identifiers
    }

    func setNotificationCategories(_ categories: Set<UNNotificationCategory>) {
        self.categories = categories
    }

    func request(_ identifier: String) -> UNNotificationRequest? {
        pending.first { $0.identifier == identifier }
    }

    /// When a pending request fires, in `calendar`.
    func fireDate(of identifier: String, calendar: Calendar) -> Date? {
        guard let trigger = request(identifier)?.trigger as? UNCalendarNotificationTrigger else { return nil }
        return calendar.date(from: trigger.dateComponents)
    }
}
