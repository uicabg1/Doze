//
//  AlarmControlModel.swift
//  Doze
//

import Foundation
import Observation

/// The bell beside the title of Wake-up and Bedtime (decision 20). One tap on the grey
/// bell sets the alarm and shows a confirmation capsule for a few seconds. Taps while the
/// capsule shows, or while the alarm is still being set, only keep it on screen, so
/// tapping fast never stacks capsules or opens the dialog by accident. Once the capsule
/// is gone, the gold bell opens the dialog to move or cancel the alarm.
@Observable
@MainActor
final class AlarmControlModel {
    enum Toast: Equatable {
        case set
        case notificationsOff
        case failed

        var duration: Duration { self == .notificationsOff ? .seconds(5) : .seconds(3) }
    }

    private(set) var toast: Toast?
    /// Shows the dialog to move or cancel the alarm.
    var isManaging = false
    /// Goes up on every alarm set or moved, for the success haptic and the bell's bounce.
    private(set) var successCount = 0

    let state: AlarmState

    @ObservationIgnored private let sleep: (Duration) async -> Void
    @ObservationIgnored private var hideTask: Task<Void, Never>?
    @ObservationIgnored private var isScheduling = false

    init(
        state: AlarmState? = nil,
        sleep: @escaping (Duration) async -> Void = { try? await Task.sleep(for: $0) }
    ) {
        self.state = state ?? .shared
        self.sleep = sleep
    }

    // MARK: Intents

    func tapBell(_ plan: AlarmPlan, now: Date = .now) async {
        if let toast {
            show(toast)
            return
        }
        if state.isSet {
            isManaging = true
            return
        }
        await schedule(plan, now: now)
    }

    func move(to plan: AlarmPlan, now: Date = .now) async {
        await schedule(plan, now: now)
    }

    func cancel() {
        state.cancel()
        hideTask?.cancel()
        toast = nil
        isManaging = false
    }

    /// Waits until the capsule's time is up (tests).
    func toastSettled() async {
        await hideTask?.value
    }

    // MARK: Helpers

    private func schedule(_ plan: AlarmPlan, now: Date) async {
        guard !isScheduling else { return }
        isScheduling = true
        defer { isScheduling = false }

        switch await state.set(plan, now: now) {
        case .scheduled:
            successCount += 1
            show(.set)
        case .denied:
            show(.notificationsOff)
        case .failed:
            show(.failed)
        }
    }

    /// Shows the capsule, or keeps it longer: one timer at a time, restarted on every call.
    private func show(_ newToast: Toast) {
        toast = newToast
        hideTask?.cancel()
        hideTask = Task { [weak self, sleep] in
            await sleep(newToast.duration)
            guard !Task.isCancelled else { return }
            self?.toast = nil
        }
    }
}
