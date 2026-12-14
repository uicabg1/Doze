//
//  CycleArcGeometryTests.swift
//  DozeTests
//

import Testing
import CoreGraphics
@testable import Doze

@MainActor
struct CycleArcGeometryTests {

    /// A 300 pt wide arc standing on y = 150.
    let geometry = CycleArcGeometry(maxCycles: 7, center: CGPoint(x: 150, y: 150), radius: 140)

    func isClose(_ a: CGPoint, _ b: CGPoint, tolerance: Double = 1e-6) -> Bool {
        abs(a.x - b.x) < tolerance && abs(a.y - b.y) < tolerance
    }

    // MARK: Progress and knob

    @Test("Progress goes from 0 to 1 and is clamped")
    func progress() {
        #expect(geometry.progress(for: 0) == 0)
        #expect(geometry.progress(for: 7) == 1)
        #expect(abs(geometry.progress(for: 5) - 5.0 / 7.0) < 1e-12)
        #expect(geometry.progress(for: 9) == 1)
        #expect(geometry.progress(for: -2) == 0)
    }

    @Test("The knob rises from the left end of the horizon, over the top, to the right end")
    func knobFollowsTheArc() {
        #expect(isClose(geometry.knobPosition(for: 0), CGPoint(x: 10, y: 150)))
        #expect(isClose(geometry.knobPosition(for: 7), CGPoint(x: 290, y: 150)))

        let top = CycleArcGeometry(maxCycles: 6, center: geometry.center, radius: 140).knobPosition(for: 3)
        #expect(isClose(top, CGPoint(x: 150, y: 10)))
    }

    // MARK: Drag mapping

    @Test("A touch maps to the nearest whole cycle along the arc")
    func touchMapsToCycles() {
        for cycles in 0...7 {
            let point = geometry.knobPosition(for: cycles)
            #expect(geometry.cycles(at: point, in: 0...7) == cycles)
        }
    }

    @Test("Touches below the horizon snap to the nearest end")
    func touchBelowHorizon() {
        #expect(geometry.cycles(at: CGPoint(x: 20, y: 190), in: 0...7) == 0)
        #expect(geometry.cycles(at: CGPoint(x: 280, y: 190), in: 0...7) == 7)
    }

    @Test("The result stays inside the allowed range")
    func touchIsClamped() {
        #expect(geometry.cycles(at: geometry.knobPosition(for: 1), in: 3...7) == 3)
    }

    // MARK: Sky window

    @Test("Dawn light grows with the cycles, always faint")
    func dawnLight() {
        let none = geometry.dawnLightOpacity(for: 0)
        let five = geometry.dawnLightOpacity(for: 5)
        let all = geometry.dawnLightOpacity(for: 7)
        #expect(none < five && five < all)
        #expect(none >= 0.03 - 1e-12 && all <= 0.12 + 1e-12)
    }

    @Test("Dawn light rises from the horizon as cycles are added, without reaching the stroke")
    func dawnLightReach() {
        let none = geometry.dawnLightReach(for: 0)
        let four = geometry.dawnLightReach(for: 4)
        let all = geometry.dawnLightReach(for: 7)
        #expect(none < four && four < all)
        #expect(abs(none - 0.35) < 1e-12)
        #expect(abs(all - 0.85) < 1e-12)
    }

    @Test("One night star per cycle, inside the arc and above the number")
    func nightStars() {
        let stars = geometry.nightStarPositions()
        #expect(stars.count == 7)
        for star in stars {
            let dx = star.x - geometry.center.x
            let dy = geometry.center.y - star.y
            let distance = (dx * dx + dy * dy).squareRoot()
            #expect(distance > geometry.radius * 0.5 && distance < geometry.radius * 0.85)
            #expect(star.y < geometry.center.y)
        }
        // Left to right, like the cycles.
        #expect(stars.map(\.x) == stars.map(\.x).sorted())
    }
}
