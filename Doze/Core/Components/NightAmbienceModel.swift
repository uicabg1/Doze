//
//  NightAmbienceModel.swift
//  Doze
//

import CoreGraphics
import Foundation

/// Where every element of the Bedtime night sky is at a given time: a few 4-point stars
/// twinkling out of step and, now and then, a shooting star crossing the frame.
/// Pure functions of time, so `NightAmbience` only draws and the motion is testable.
nonisolated struct NightAmbienceModel: Sendable {

    /// A 4-point star; `x` and `y` are fractions of the sky (top of the screen to the horizon).
    struct Star: Sendable {
        let x: Double
        let y: Double
        let size: Double
        /// Seconds for a full twinkle.
        let period: Double
        /// Offset in the cycle (0–1) so the stars don't pulse together.
        let phase: Double
    }

    /// A shooting star at one instant: a bright head and the end of its fading tail.
    struct ShootingStar: Sendable, Equatable {
        let head: CGPoint
        let tail: CGPoint
        let opacity: Double
    }

    /// Where a shooting star starts and which way it falls.
    private struct Lane: Sendable {
        /// Starting height as a fraction of the sky.
        let y: Double
        /// 1 = left to right, -1 = right to left.
        let direction: Double
    }

    /// Stars never go fully out: night stars twinkle, dawn stars fade away.
    static let starMinOpacity = 0.38
    static let starMaxOpacity = 0.93
    /// Space kept between a star and the moon medallion's edge.
    static let moonClearance = 12.0

    /// Seconds into each schedule when a shooting star starts (gaps of 14, 22 and 17 s).
    static let shootingStarStarts: [Double] = [0, 14, 36]
    /// Length of the whole schedule, after which it repeats.
    static let shootingStarPeriod = 53.0
    /// Seconds a shooting star takes to cross the frame.
    static let shootingStarDuration = 1.1
    static let shootingStarMaxOpacity = 0.7
    static let shootingStarTailLength = 64.0
    /// Steepest fall, in degrees below the horizontal.
    static let shootingStarMaxAngle = 25.0

    /// Spread along the edges and the top, away from the moon, the title and the
    /// Dynamic Island. 5–8 pt: at most 1 pt over the arc's 7 pt stars (decision 11).
    let stars: [Star] = [
        Star(x: 0.07, y: 0.07, size: 7, period: 7.2, phase: 0.00),
        Star(x: 0.24, y: 0.13, size: 5, period: 8.4, phase: 0.35),
        Star(x: 0.28, y: 0.04, size: 6, period: 6.4, phase: 0.70),
        Star(x: 0.72, y: 0.10, size: 5, period: 8.8, phase: 0.15),
        Star(x: 0.84, y: 0.04, size: 8, period: 7.6, phase: 0.55),
        Star(x: 0.95, y: 0.17, size: 6, period: 6.9, phase: 0.90),
        Star(x: 0.05, y: 0.33, size: 6, period: 8.1, phase: 0.25),
        Star(x: 0.13, y: 0.57, size: 5, period: 6.6, phase: 0.62),
        Star(x: 0.92, y: 0.44, size: 7, period: 7.3, phase: 0.80),
        Star(x: 0.87, y: 0.71, size: 5, period: 8.6, phase: 0.45),
        Star(x: 0.06, y: 0.83, size: 6, period: 7.0, phase: 0.10),
    ]

    private let lanes: [Lane] = [
        Lane(y: 0.12, direction: -1),
        Lane(y: 0.16, direction: 1),
        Lane(y: 0.24, direction: -1),
    ]

    // MARK: Stars

    /// Twinkles between `starMinOpacity` and `starMaxOpacity`.
    func starOpacity(index: Int, at time: Double) -> Double {
        let star = stars[index]
        let cycle = Self.fraction(time / star.period + star.phase)
        let wave = 0.5 * (1 + cos(2 * .pi * cycle))
        return Self.starMinOpacity + (Self.starMaxOpacity - Self.starMinOpacity) * wave
    }

    /// Star centers in a sky of `size`. A star that would touch the moon medallion
    /// (the circle inscribed in `moon`) is pushed straight out from its center.
    func starPositions(in size: CGSize, avoiding moon: CGRect?) -> [CGPoint] {
        stars.map { star in
            var point = CGPoint(x: star.x * size.width, y: star.y * size.height)
            guard let moon else { return point }

            let center = CGPoint(x: moon.midX, y: moon.midY)
            let minimum = min(moon.width, moon.height) / 2 + Self.moonClearance + star.size / 2
            let dx = point.x - center.x
            let dy = point.y - center.y
            let distance = hypot(dx, dy)
            if distance < minimum {
                // A star at the exact center goes straight up.
                let unit = distance > 0 ? CGVector(dx: dx / distance, dy: dy / distance) : CGVector(dx: 0, dy: -1)
                point = CGPoint(x: center.x + unit.dx * minimum, y: center.y + unit.dy * minimum)
            }
            let inset = star.size / 2
            point.x = min(max(point.x, inset), size.width - inset)
            point.y = min(max(point.y, inset), size.height - inset)
            return point
        }
    }

    // MARK: Shooting stars

    /// The shooting star at `time`, or `nil` between passes. It enters from one side of
    /// the frame, falls gently and leaves through the other, always above the horizon.
    func shootingStar(at time: Double, in size: CGSize) -> ShootingStar? {
        let elapsed = Self.fraction(time / Self.shootingStarPeriod) * Self.shootingStarPeriod
        guard let pass = Self.shootingStarStarts.lastIndex(where: { $0 <= elapsed }) else { return nil }
        let progress = (elapsed - Self.shootingStarStarts[pass]) / Self.shootingStarDuration
        guard progress < 1 else { return nil }

        let lane = lanes[pass % lanes.count]
        let tail = Self.shootingStarTailLength
        let travel = size.width + 2 * tail
        let startY = lane.y * size.height
        // Fall at most `shootingStarMaxAngle`, less if the sky is short, so the head ends
        // well above the horizon.
        let fall = min(travel * tan(Self.shootingStarMaxAngle * .pi / 180), size.height * 0.7 - startY)
        let length = hypot(travel, fall)
        let unit = CGVector(dx: lane.direction * travel / length, dy: fall / length)

        let startX = lane.direction > 0 ? -tail : size.width + tail
        let head = CGPoint(
            x: startX + lane.direction * travel * progress,
            y: startY + fall * progress
        )
        let end = CGPoint(x: head.x - unit.dx * tail, y: head.y - unit.dy * tail)
        return ShootingStar(head: head, tail: end, opacity: Self.shootingStarMaxOpacity * Self.envelope(progress))
    }

    /// Quick fade in, a short hold, then a longer fade out.
    private static func envelope(_ progress: Double) -> Double {
        if progress < 0.15 { return progress / 0.15 }
        if progress > 0.7 { return max(0, (1 - progress) / 0.3) }
        return 1
    }

    /// Fractional part in [0, 1), also for negative values.
    private static func fraction(_ value: Double) -> Double {
        value - floor(value)
    }
}
