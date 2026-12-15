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

    @ObservationIgnored private let clock: ClockFormatter
    @ObservationIgnored private let sleep: (Duration) async -> Void
    @ObservationIgnored private var hideTask: Task<Void, Never>?
    @ObservationIgnored private var isScheduling = false

    init(
        state: AlarmState? = nil,
        clock: ClockFormatter = ClockFormatter(locale: .autoupdatingCurrent, timeZone: .autoupdatingCurrent),
        sleep: @escaping (Duration) async -> Void = { try? await Task.sleep(for: $0) }
    ) {
        self.state = state ?? .shared
        self.clock = clock
        self.sleep = sleep
    }

    // MARK: Words

    /// The capsule: what was set, or why nothing was. `compact` keeps only the first part,
    /// for when the full line doesn't fit (large text).
    func toastText(now: Date = .now, compact: Bool = false) -> String {
        switch toast {
        case .set:
            guard let plan = state.plan else { return "" }
            if plan.includesBedtimeReminder, plan.bedTime > now {
                return compact
                    ? "Alarm and reminder set"
                    : "Reminder \(clock.text(plan.bedTime)) · alarm \(clock.text(plan.wakeTime))"
            }
            let alarm = "Alarm set for \(clock.text(plan.wakeTime))"
            return compact ? alarm : "\(alarm) · in \(timeLeft(until: plan.wakeTime, now: now))"
        case .notificationsOff:
            return compact ? "Notifications are off" : "Notifications are off · Open Settings"
        case .failed:
            return compact ? "Couldn't set the alarm" : "Couldn't set the alarm · Try again"
        case nil:
            return ""
        }
    }

    /// The dialog's title: what is set and when it rings.
    func dialogTitle(now: Date = .now) -> String {
        guard let plan = state.plan else { return "" }
        if plan.includesBedtimeReminder, plan.bedTime > now {
            return "Reminder at \(clock.text(plan.bedTime)) · alarm at \(clock.text(plan.wakeTime))"
        }
        return "Alarm at \(clock.text(plan.wakeTime)) · rings in \(timeLeft(until: plan.wakeTime, now: now))"
    }

    /// "Move alarm to …" when the screen now shows another wake-up time, "Move reminder
    /// to …" when only the bedtime changed; `nil` when the alarm already matches.
    func moveTitle(to plan: AlarmPlan) -> String? {
        guard let current = state.plan else { return nil }
        if !current.ringsAtSameMinute(as: plan) {
            return "Move alarm to \(clock.text(plan.wakeTime))"
        }
        if plan.includesBedtimeReminder,
           AlarmPlan.minute(of: plan.bedTime) != AlarmPlan.minute(of: current.bedTime) || !current.includesBedtimeReminder {
            return "Move reminder to \(clock.text(plan.bedTime))"
        }
        return nil
    }

    var cancelTitle: String {
        state.plan?.includesBedtimeReminder == true ? "Cancel alarm & reminder" : "Cancel alarm"
    }

    func timeText(_ date: Date) -> String { clock.text(date) }

    private func timeLeft(until date: Date, now: Date) -> String {
        ClockFormatter.duration(minutes: max(0, Int(AlarmPlan.minute(of: date).timeIntervalSince(now) / 60)))
    }

    // MARK: Intents

    func tapBell(_ plan: AlarmPlan, now: Date = .now) async {
        state.refresh(now: now)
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

    #if DEBUG
    /// `-alarmPreview set|toast|denied` (screenshots): shows a state without asking for
    /// permission or scheduling anything.
    func applyLaunchPreview(_ plan: AlarmPlan) {
        switch UserDefaults.standard.string(forKey: "alarmPreview") {
        case "set":
            state.preview(plan)
        case "toast":
            state.preview(plan)
            toast = .set
        case "denied":
            toast = .notificationsOff
        default:
            break
        }
    }
    #endif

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
