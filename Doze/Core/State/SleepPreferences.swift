//
//  SleepPreferences.swift
//  Doze
//

import Foundation
import Observation

/// What Settings lets you change and the other screens read: how long you take to fall
/// asleep and how many cycles you usually plan. Stored in UserDefaults and observable,
/// so a change in Settings shows up right away on Wake-up, Bedtime, Energy and Logs.
@Observable
@MainActor
final class SleepPreferences {
    static let shared = SleepPreferences()

    static let latencyKey = "settings.latencyMinutes"
    static let planCyclesKey = "settings.planCycles"

    static let latencyRange = 0...60
    static let latencyStep = 5
    static let defaultLatency = 15
    static let planRange = 3...7
    static let defaultPlanCycles = 5

    /// Minutes it takes you to fall asleep, 0–60 in steps of 5.
    var latencyMinutes: Int {
        get { storedLatency }
        set {
            storedLatency = Self.normalizedLatency(newValue)
            defaults.set(storedLatency, forKey: Self.latencyKey)
        }
    }

    /// The cycles you usually sleep, 3–7.
    var planCycles: Int {
        get { storedPlan }
        set {
            storedPlan = Self.normalizedPlan(newValue)
            defaults.set(storedPlan, forKey: Self.planCyclesKey)
        }
    }

    private var storedLatency: Int
    private var storedPlan: Int
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        storedLatency = Self.normalizedLatency(defaults.object(forKey: Self.latencyKey) as? Int ?? Self.defaultLatency)
        storedPlan = Self.normalizedPlan(defaults.object(forKey: Self.planCyclesKey) as? Int ?? Self.defaultPlanCycles)
    }

    private static func normalizedLatency(_ minutes: Int) -> Int {
        let clamped = min(max(minutes, latencyRange.lowerBound), latencyRange.upperBound)
        return Int((Double(clamped) / Double(latencyStep)).rounded()) * latencyStep
    }

    private static func normalizedPlan(_ cycles: Int) -> Int {
        min(max(cycles, planRange.lowerBound), planRange.upperBound)
    }
}
