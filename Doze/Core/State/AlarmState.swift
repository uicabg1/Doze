//
//  AlarmState.swift
//  Doze
//

import Foundation
import Observation
import UserNotifications

/// The one alarm Doze keeps (ADR-006), shared by Wake-up and Bedtime: setting it on one
/// screen turns the bell gold on both. Remembered in UserDefaults until it rings out,
/// you cancel it, or you confirm you're up.
@Observable
@MainActor
final class AlarmState {
    static let shared = AlarmState(manager: NotificationManager())

    static let planKey = "alarm.plan"
    /// The alarm is over once its last repeat has rung.
    static var lastRepeatMinutes: Int { NotificationManager.repeatOffsets.last ?? 0 }

    enum SetResult: Equatable {
        case scheduled
        /// Notifications are off for Doze.
        case denied
        /// The time already passed, or the system refused the request.
        case failed
    }

    private(set) var plan: AlarmPlan?
    /// Goes up every time you confirm you're up, so the app can open Energy.
    private(set) var confirmationCount = 0

    var isSet: Bool { plan != nil }

    /// Saves the confirmed night (set by the app, which owns the SwiftData container).
    @ObservationIgnored var logNight: ((WakeUpConfirmation) throws -> Void)?

    @ObservationIgnored let manager: NotificationManager
    @ObservationIgnored private let defaults: UserDefaults

    init(manager: NotificationManager, defaults: UserDefaults = .standard) {
        self.manager = manager
        self.defaults = defaults
        self.plan = defaults.data(forKey: Self.planKey).flatMap { try? JSONDecoder().decode(AlarmPlan.self, from: $0) }
        manager.onWakeUpConfirmed = { [weak self] in self?.wakeUpConfirmed($0) }
    }

    // MARK: Intents

    /// Sets (or replaces) the alarm. Asks for permission the first time.
    func set(_ newPlan: AlarmPlan, now: Date = .now) async -> SetResult {
        guard AlarmPlan.minute(of: newPlan.wakeTime) > now else { return .failed }

        switch await manager.authorizationStatus() {
        case .notDetermined:
            guard await manager.requestAuthorization() else { return .denied }
        case .denied:
            return .denied
        default:
            break
        }

        do {
            try await manager.schedule(newPlan, now: now)
        } catch {
            manager.cancelAll()
            store(nil)
            return .failed
        }
        store(newPlan)
        return .scheduled
    }

    func cancel() {
        manager.cancelAll()
        store(nil)
    }

    /// Forgets the alarm once its last repeat has rung.
    func refresh(now: Date = .now) {
        guard let plan else { return }
        let end = AlarmPlan.minute(of: plan.wakeTime).addingTimeInterval(TimeInterval(Self.lastRepeatMinutes * 60))
        if now > end { store(nil) }
    }

    #if DEBUG
    /// Shows `plan` as set, in memory only (screenshots).
    func preview(_ plan: AlarmPlan) {
        self.plan = plan
    }
    #endif

    // MARK: Helpers

    private func wakeUpConfirmed(_ confirmation: WakeUpConfirmation) {
        try? logNight?(confirmation)
        store(nil)
        confirmationCount += 1
    }

    private func store(_ newPlan: AlarmPlan?) {
        plan = newPlan
        if let newPlan, let data = try? JSONEncoder().encode(newPlan) {
            defaults.set(data, forKey: Self.planKey)
        } else {
            defaults.removeObject(forKey: Self.planKey)
        }
    }
}
