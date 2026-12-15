//
//  AlarmStateTests.swift
//  DozeTests
//

import Testing
import Foundation
import UserNotifications
@testable import Doze

/// The one alarm both screens share: permission, scheduling, remembering it,
/// letting it expire and logging the night when you confirm.
@MainActor
struct AlarmStateTests {
    let utc = TimeZone(identifier: "UTC")!
    let center = FakeNotificationCenter()
    let defaults: UserDefaults
    let manager: NotificationManager

    init() {
        let suite = "AlarmStateTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        manager = NotificationManager(center: center, locale: Locale(identifier: "en_US"), timeZone: utc)
    }

    func makeState() -> AlarmState {
        AlarmState(manager: manager, defaults: defaults)
    }

    func date(day: Int, hour: Int, minute: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    var plan: AlarmPlan {
        AlarmPlan(
            wakeTime: date(day: 15, hour: 7), bedTime: date(day: 14, hour: 23, minute: 15),
            latencyMinutes: 15, cycles: 5, includesBedtimeReminder: true
        )
    }

    var tonight: Date { date(day: 14, hour: 22) }

    @Test("With permission, setting schedules the alarm and remembers it")
    func setsAlarm() async {
        let state = makeState()
        #expect(await state.set(plan, now: tonight) == .scheduled)
        #expect(state.plan == plan)
        #expect(center.pending.count == 4)
    }

    @Test("The alarm is remembered on the next launch")
    func remembersAlarm() async {
        _ = await makeState().set(plan, now: tonight)
        #expect(makeState().plan == plan)
    }

    @Test("The first time, it asks for permission and then schedules")
    func asksPermissionFirst() async {
        center.status = .notDetermined
        let state = makeState()
        #expect(await state.set(plan, now: tonight) == .scheduled)
        #expect(center.authorizationRequests == 1)
        #expect(state.isSet)
    }

    @Test("Without permission nothing is scheduled and the state says so")
    func deniedPermission() async {
        center.status = .notDetermined
        center.grantsPermission = false
        let state = makeState()
        #expect(await state.set(plan, now: tonight) == .denied)
        #expect(!state.isSet)
        #expect(center.pending.isEmpty)

        // Already denied: no second dialog.
        #expect(await state.set(plan, now: tonight) == .denied)
        #expect(center.authorizationRequests == 1)
    }

    @Test("A wake-up time that already passed can't be set")
    func pastWakeUpFails() async {
        let state = makeState()
        #expect(await state.set(plan, now: date(day: 15, hour: 7, minute: 1)) == .failed)
        #expect(!state.isSet)
    }

    @Test("If the system refuses the request, the alarm is not set")
    func schedulingErrorFails() async {
        center.failsToAdd = true
        let state = makeState()
        #expect(await state.set(plan, now: tonight) == .failed)
        #expect(!state.isSet)
    }

    @Test("Cancelling forgets the alarm and removes its notifications")
    func cancels() async {
        let state = makeState()
        _ = await state.set(plan, now: tonight)
        state.cancel()
        #expect(!state.isSet)
        #expect(center.pending.isEmpty)
        #expect(makeState().plan == nil)
    }

    @Test("Once the last repeat has passed, the alarm is gone")
    func expires() async {
        let state = makeState()
        _ = await state.set(plan, now: tonight)

        state.refresh(now: date(day: 15, hour: 7, minute: 10))
        #expect(state.isSet)
        state.refresh(now: date(day: 15, hour: 7, minute: 11))
        #expect(!state.isSet)
    }

    @Test("Confirming you're up logs the night, ends the alarm and is announced")
    func confirmationLogsNight() async {
        let state = makeState()
        _ = await state.set(plan, now: tonight)
        var logged: WakeUpConfirmation?
        state.logNight = { logged = $0 }

        let confirmation = WakeUpConfirmation(bedTime: plan.bedTime, wakeTime: date(day: 15, hour: 7, minute: 4), latencyMinutes: 15)
        manager.handle(confirmation)

        #expect(logged == confirmation)
        #expect(!state.isSet)
        #expect(state.confirmationCount == 1)
    }

    @Test("Two alarms are the same when they ring on the same minute")
    func sameMinute() {
        let moved = AlarmPlan(
            wakeTime: plan.wakeTime.addingTimeInterval(42), bedTime: plan.bedTime,
            latencyMinutes: 15, cycles: 5, includesBedtimeReminder: true
        )
        #expect(plan.ringsAtSameMinute(as: moved))
        let later = AlarmPlan(
            wakeTime: plan.wakeTime.addingTimeInterval(60), bedTime: plan.bedTime,
            latencyMinutes: 15, cycles: 5, includesBedtimeReminder: true
        )
        #expect(!plan.ringsAtSameMinute(as: later))
    }
}
