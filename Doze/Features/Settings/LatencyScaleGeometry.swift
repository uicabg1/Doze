//
//  LatencyScaleGeometry.swift
//  Doze
//

import Foundation

/// Where the marks of the latency scale sit, and which one a finger is on.
/// The scale has one mark every 5 min from 0 to 60, each centered in an equal slot.
struct LatencyScaleGeometry {
    let width: Double

    static var marks: [Int] {
        Array(stride(from: SleepPreferences.latencyRange.lowerBound,
                     through: SleepPreferences.latencyRange.upperBound,
                     by: SleepPreferences.latencyStep))
    }

    /// The minutes of the mark nearest to `x`; past either end, the first or last mark.
    func minutes(at x: Double) -> Int {
        let marks = Self.marks
        guard width > 0, !marks.isEmpty else { return marks.first ?? 0 }
        let slot = width / Double(marks.count)
        let index = Int((x / slot - 0.5).rounded())
        return marks[min(max(index, 0), marks.count - 1)]
    }
}
