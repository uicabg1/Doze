//
//  CycleArcGeometry.swift
//  Doze
//

import CoreGraphics
import Foundation

/// Geometry of the cycle arc: a semicircle standing on the horizon, the path the
/// sun (or moon) follows. Pure math, so the view only draws.
nonisolated struct CycleArcGeometry: Sendable {
    /// Cycles at which the arc is full.
    let maxCycles: Int
    /// Middle of the horizon line, the arc's center.
    let center: CGPoint
    let radius: Double

    /// Faintest and brightest dawn light inside the arc (sky window variant).
    /// Kept low so it never competes with the sun illustration above.
    static let dawnLightRange: ClosedRange<Double> = 0.03...0.12
    /// How far up the dome the dawn light reaches, as a fraction of the inner radius.
    /// It rises with the cycles but never touches the stroke.
    static let dawnLightReachRange: ClosedRange<Double> = 0.35...0.85

    /// 0 with no cycles, 1 with `maxCycles`.
    func progress(for cycles: Int) -> Double {
        guard maxCycles > 0 else { return 0 }
        return min(max(Double(cycles) / Double(maxCycles), 0), 1)
    }

    /// Where the knob sits: from the left end of the horizon, over the top, to the right end.
    func knobPosition(for cycles: Int) -> CGPoint {
        point(atAngle: .pi * (1 - progress(for: cycles)), distance: radius)
    }

    /// Nearest whole cycle to a touch. Touches below the horizon go to the closest end.
    func cycles(at point: CGPoint, in range: ClosedRange<Int>) -> Int {
        let dx = point.x - center.x
        let dy = center.y - point.y
        let angle = atan2(max(dy, 0), dx)
        let fraction = 1 - angle / .pi
        let raw = Int((fraction * Double(maxCycles)).rounded())
        return min(max(raw, range.lowerBound), range.upperBound)
    }

    /// Opacity of the dawn light inside the arc: more cycles, more light.
    func dawnLightOpacity(for cycles: Int) -> Double {
        let range = Self.dawnLightRange
        return range.lowerBound + (range.upperBound - range.lowerBound) * progress(for: cycles)
    }

    /// Reach of the dawn light: like the sun on the knob, it climbs as cycles are added.
    func dawnLightReach(for cycles: Int) -> Double {
        let range = Self.dawnLightReachRange
        return range.lowerBound + (range.upperBound - range.lowerBound) * progress(for: cycles)
    }

    /// One star per cycle inside the arc, left to right, on two alternating rings
    /// so they clear the number in the middle.
    func nightStarPositions() -> [CGPoint] {
        (0..<maxCycles).map { index in
            let angle = .pi * (1 - (Double(index) + 0.5) / Double(maxCycles))
            let ring = index.isMultiple(of: 2) ? 0.62 : 0.76
            return point(atAngle: angle, distance: radius * ring)
        }
    }

    private func point(atAngle angle: Double, distance: Double) -> CGPoint {
        CGPoint(x: center.x + cos(angle) * distance, y: center.y - sin(angle) * distance)
    }
}
