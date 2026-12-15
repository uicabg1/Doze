//
//  EnergyLevel.swift
//  Doze
//

import Foundation

/// How rested you feel after waking up, from 1 to 5. Stored as `SleepRecord.energyLevel`.
enum EnergyLevel: Int, CaseIterable, Comparable, Sendable {
    case drained = 1
    case groggy
    case okay
    case rested
    case charged

    /// Stored in `SleepRecord.energyLevel` for a night logged from the alarm's "I'm up"
    /// and not rated yet (ADR-006). `EnergyLevel(rawValue:)` gives `nil` for it.
    static let unrated = 0

    /// One calm word for the level, shown under the battery.
    var title: String {
        switch self {
        case .drained: "Drained"
        case .groggy: "Groggy"
        case .okay: "Okay"
        case .rested: "Rested"
        case .charged: "Charged"
        }
    }

    /// What VoiceOver reads for the selector, e.g. "4 of 5, Rested".
    var accessibilityValue: String {
        "\(rawValue) of \(Self.allCases.count), \(title)"
    }

    /// One level up, staying at `.charged`.
    var next: EnergyLevel { EnergyLevel(rawValue: rawValue + 1) ?? self }

    /// One level down, staying at `.drained`.
    var previous: EnergyLevel { EnergyLevel(rawValue: rawValue - 1) ?? self }

    static func < (lhs: EnergyLevel, rhs: EnergyLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}
