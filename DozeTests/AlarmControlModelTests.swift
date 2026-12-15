//
//  AlarmControlModelTests.swift
//  DozeTests
//

import Testing
import Foundation
import UserNotifications
@testable import Doze

/// The bell beside the title: one tap sets the alarm and shows the capsule; taps while the
/// capsule shows only keep it there; the gold bell opens the dialog to move or cancel.
@MainActor
struct AlarmControlModelTests {
    let utc = TimeZone(identifier: "UTC")!
    let center = FakeNotificationCenter()
    let state: AlarmState

    init() {
        let suite = "AlarmControlModelTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let manager = NotificationManager(center: center, locale: Locale(identifier: "en_US"), timeZone: utc)
        state = AlarmState(manager: manager, defaults: defaults)
    }

    func date(day: Int, hour: Int, minute: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func plan(wakeMinute: Int = 0) -> AlarmPlan {
        AlarmPlan(
            wakeTime: date(day: 15, hour: 7, minute: wakeMinute), bedTime: date(day: 14, hour: 23, minute: 15),
            latencyMinutes: 15, cycles: 5, includesBedtimeReminder: false
        )
    }

    var tonight: Date { date(day: 14, hour: 22) }

    /// The capsule stays until the test says so.
    func modelHoldingToast() -> AlarmControlModel {
        AlarmControlModel(state: state, sleep: { _ in try? await Task.sleep(for: .seconds(60)) })
    }

    /// The capsule's time runs out right away.
    func modelWithInstantToast() -> AlarmControlModel {
        AlarmControlModel(state: state, sleep: { _ in })
    }

    @Test("One tap on the grey bell sets the alarm and shows the capsule")
    func tapSetsAlarm() async {
        let model = modelHoldingToast()
        await model.tapBell(plan(), now: tonight)

        #expect(state.isSet)
        #expect(model.toast == .set)
        #expect(model.successCount == 1)
        #expect(!model.isManaging)
    }

    @Test("Tapping again and again while the capsule shows sets nothing new and opens no dialog")
    func spamWhileToastShows() async {
        let model = modelHoldingToast()
        for _ in 0..<6 { await model.tapBell(plan(), now: tonight) }

        #expect(center.addCount == 3)   // one alarm and its two repeats
        #expect(model.successCount == 1)
        #expect(model.toast == .set)
        #expect(!model.isManaging)
    }

    @Test("Taps that arrive while the alarm is still being set are ignored")
    func spamWhileScheduling() async {
        center.status = .notDetermined
        let model = modelHoldingToast()
        async let first: Void = model.tapBell(plan(), now: tonight)
        async let second: Void = model.tapBell(plan(), now: tonight)
        _ = await (first, second)

        #expect(center.authorizationRequests == 1)
        #expect(center.addCount == 3)
        #expect(model.successCount == 1)
    }

    @Test("The capsule leaves on its own, and then the gold bell opens the dialog")
    func goldBellOpensDialog() async {
        let model = modelWithInstantToast()
        await model.tapBell(plan(), now: tonight)
        await model.toastSettled()
        #expect(model.toast == nil)

        await model.tapBell(plan(), now: tonight)
        #expect(model.isManaging)
        #expect(center.addCount == 3)
    }

    @Test("Without permission the capsule says notifications are off, and no alarm is set")
    func deniedShowsNotice() async {
        center.status = .denied
        let model = modelHoldingToast()
        await model.tapBell(plan(), now: tonight)

        #expect(model.toast == .notificationsOff)
        #expect(!state.isSet)
        #expect(model.successCount == 0)
    }

    @Test("A failed alarm says so in the capsule")
    func failureShowsNotice() async {
        center.failsToAdd = true
        let model = modelHoldingToast()
        await model.tapBell(plan(), now: tonight)
        #expect(model.toast == .failed)
        #expect(!state.isSet)
    }

    @Test("Moving the alarm reschedules it at the new time and confirms with the capsule")
    func movesAlarm() async {
        let model = modelWithInstantToast()
        await model.tapBell(plan(), now: tonight)
        await model.toastSettled()

        await model.move(to: plan(wakeMinute: 30), now: tonight)
        #expect(state.plan?.wakeTime == date(day: 15, hour: 7, minute: 30))
        #expect(model.toast == .set)
        #expect(model.successCount == 2)
    }

    @Test("Cancelling turns the bell grey and hides any capsule")
    func cancels() async {
        let model = modelHoldingToast()
        await model.tapBell(plan(), now: tonight)
        model.cancel()

        #expect(!state.isSet)
        #expect(model.toast == nil)
        #expect(center.pending.isEmpty)
    }
}
