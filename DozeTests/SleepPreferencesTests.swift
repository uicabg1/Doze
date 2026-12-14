//
//  SleepPreferencesTests.swift
//  DozeTests
//

import Testing
import Foundation
@testable import Doze

@MainActor
struct SleepPreferencesTests {

    let suite = "SleepPreferencesTests.\(UUID().uuidString)"
    let defaults: UserDefaults

    init() {
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
    }

    @Test("On first launch you fall asleep in 15 min and plan 5 cycles")
    func defaultsOnFirstLaunch() {
        let preferences = SleepPreferences(defaults: defaults)
        #expect(preferences.latencyMinutes == 15)
        #expect(preferences.planCycles == 5)
    }

    @Test("Both values are remembered for the next launch")
    func valuesPersist() {
        let preferences = SleepPreferences(defaults: defaults)
        preferences.latencyMinutes = 25
        preferences.planCycles = 6

        let reopened = SleepPreferences(defaults: defaults)
        #expect(reopened.latencyMinutes == 25)
        #expect(reopened.planCycles == 6)
    }

    @Test("The latency stays within 0–60 min", arguments: [(-10, 0), (75, 60), (60, 60), (0, 0)])
    func latencyIsClamped(input: Int, expected: Int) {
        let preferences = SleepPreferences(defaults: defaults)
        preferences.latencyMinutes = input
        #expect(preferences.latencyMinutes == expected)
    }

    @Test("The latency snaps to steps of 5 min", arguments: [(12, 10), (13, 15), (22, 20), (58, 60)])
    func latencySnapsToStep(input: Int, expected: Int) {
        let preferences = SleepPreferences(defaults: defaults)
        preferences.latencyMinutes = input
        #expect(preferences.latencyMinutes == expected)
    }

    @Test("The plan stays within 3–7 cycles", arguments: [(1, 3), (9, 7), (4, 4)])
    func planIsClamped(input: Int, expected: Int) {
        let preferences = SleepPreferences(defaults: defaults)
        preferences.planCycles = input
        #expect(preferences.planCycles == expected)
    }

    @Test("A stored value out of range is corrected when read")
    func storedValuesAreCorrected() {
        defaults.set(240, forKey: SleepPreferences.latencyKey)
        defaults.set(0, forKey: SleepPreferences.planCyclesKey)

        let preferences = SleepPreferences(defaults: defaults)
        #expect(preferences.latencyMinutes == 60)
        #expect(preferences.planCycles == 3)
    }
}
