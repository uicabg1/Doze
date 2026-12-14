//
//  DawnAmbienceModel.swift
//  Doze
//

import CoreGraphics
import Foundation

/// Where every element of the Wake-up dawn sky is at a given time.
/// Pure functions of time, so `DawnAmbience` only draws and the motion is testable.
nonisolated struct DawnAmbienceModel: Sendable {

    /// A 4-point star; `x` and `y` are fractions of the sky's size.
    struct Star: Sendable {
        let x: Double
        let y: Double
        let size: Double
        /// Seconds for a full fade out and back.
        let period: Double
        /// Offset in the cycle (0–1) so the stars don't pulse together.
        let phase: Double
    }

    /// A thin straight cloud line drifting left to right.
    struct Streak: Sendable {
        /// Height as a fraction of the sky.
        let y: Double
        /// Length as a fraction of the sky's width.
        let length: Double
        /// Seconds to cross the whole sky.
        let duration: Double
        let phase: Double
        let opacity: Double
    }

    /// A faint ray of light from the sun's center.
    struct Beam: Sendable {
        /// Resting angle in degrees, 0 = straight up, negative = left.
        let angle: Double
        /// Length as a fraction of the sun block's width.
        let length: Double
        let period: Double
        let phase: Double
    }

    static let starMaxOpacity = 0.85
    static let streakMaxOpacity = 0.3
    /// Seconds between the start of two bird flights.
    static let birdInterval = 26.0
    /// Seconds the birds take to cross the sky.
    static let birdFlightDuration = 9.0
    static let beamMaxSway = 3.0
    /// Faint enough that the beams never add glare to the amber sky.
    static let beamMaxOpacity = 0.06

    let stars: [Star] = [
        Star(x: 0.08, y: 0.05, size: 7, period: 7.0, phase: 0.00),
        Star(x: 0.21, y: 0.15, size: 5, period: 8.5, phase: 0.35),
        Star(x: 0.33, y: 0.03, size: 6, period: 6.2, phase: 0.70),
        Star(x: 0.46, y: 0.20, size: 4, period: 9.0, phase: 0.15),
        Star(x: 0.58, y: 0.07, size: 8, period: 7.6, phase: 0.55),
        Star(x: 0.70, y: 0.17, size: 5, period: 6.8, phase: 0.90),
        Star(x: 0.82, y: 0.04, size: 6, period: 8.1, phase: 0.25),
        Star(x: 0.93, y: 0.13, size: 4, period: 6.5, phase: 0.62),
        Star(x: 0.14, y: 0.23, size: 4, period: 7.9, phase: 0.80),
    ]

    let streaks: [Streak] = [
        Streak(y: 0.30, length: 0.38, duration: 55, phase: 0.10, opacity: 0.30),
        Streak(y: 0.36, length: 0.22, duration: 42, phase: 0.60, opacity: 0.22),
        Streak(y: 0.44, length: 0.30, duration: 68, phase: 0.35, opacity: 0.18),
        Streak(y: 0.52, length: 0.18, duration: 48, phase: 0.85, opacity: 0.25),
    ]

    /// Lengths keep each beam inside the sun block, so it fades out before the edge.
    let beams: [Beam] = [
        Beam(angle: -62, length: 0.50, period: 13, phase: 0.00),
        Beam(angle: -38, length: 0.44, period: 16, phase: 0.40),
        Beam(angle: -14, length: 0.37, period: 11, phase: 0.75),
        Beam(angle: 14, length: 0.37, period: 15, phase: 0.20),
        Beam(angle: 38, length: 0.44, period: 12, phase: 0.55),
        Beam(angle: 62, length: 0.50, period: 17, phase: 0.90),
    ]

    // MARK: Stars

    /// Fades between 0 and `starMaxOpacity`: the last stars going out at dawn.
    func starOpacity(index: Int, at time: Double) -> Double {
        let star = stars[index]
        let cycle = Self.fraction(time / star.period + star.phase)
        return Self.starMaxOpacity * 0.5 * (1 + cos(2 * .pi * cycle))
    }

    // MARK: Cloud streaks

    /// Leading x of a streak. It enters from the left edge and leaves on the right.
    func streakX(index: Int, at time: Double, width: Double) -> Double {
        let streak = streaks[index]
        let length = streak.length * width
        let progress = Self.fraction(time / streak.duration + streak.phase)
        return -length + progress * (width + length)
    }

    // MARK: Birds

    /// Center of the trio of birds, or `nil` between flights.
    func birdPosition(at time: Double, in size: CGSize) -> CGPoint? {
        let elapsed = Self.fraction(time / Self.birdInterval) * Self.birdInterval
        guard elapsed < Self.birdFlightDuration else { return nil }
        let progress = elapsed / Self.birdFlightDuration
        let margin = 32.0
        let x = -margin + progress * (size.width + 2 * margin)
        // A slow climb with a gentle swell, like birds leaving at sunrise.
        let y = size.height * (0.34 - 0.10 * progress + 0.02 * sin(progress * 2 * .pi))
        return CGPoint(x: x, y: y)
    }

    /// Wing position from -1 (down) to 1 (up).
    func wingFlap(at time: Double) -> Double {
        sin(2 * .pi * Self.fraction(time / 0.9))
    }

    // MARK: Beams

    /// Degrees the beam is rotated from its resting angle, within ±`beamMaxSway`.
    func beamSway(index: Int, at time: Double) -> Double {
        let beam = beams[index]
        return Self.beamMaxSway * sin(2 * .pi * Self.fraction(time / beam.period + beam.phase))
    }

    /// Breathes between about half and all of `beamMaxOpacity`.
    func beamOpacity(index: Int, at time: Double) -> Double {
        let beam = beams[index]
        let wave = sin(2 * .pi * Self.fraction(time / (beam.period * 0.8) + beam.phase))
        return Self.beamMaxOpacity * (0.55 + 0.45 * wave)
    }

    /// Fractional part in [0, 1), also for negative values.
    private static func fraction(_ value: Double) -> Double {
        value - floor(value)
    }
}
