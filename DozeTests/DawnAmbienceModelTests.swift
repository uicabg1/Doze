//
//  DawnAmbienceModelTests.swift
//  DozeTests
//

import Testing
import CoreGraphics
@testable import Doze

@MainActor
struct DawnAmbienceModelTests {

    let model = DawnAmbienceModel()
    let sky = CGSize(width: 390, height: 300)
    /// A spread of times, including large ones like `timeIntervalSinceReferenceDate`.
    let times: [Double] = [0, 0.4, 3.7, 12.5, 26, 61.2, 300, 812_345_678.9]

    // MARK: Stars

    @Test("Star opacity stays between 0 and its ceiling")
    func starOpacityInRange() {
        for index in model.stars.indices {
            for t in times {
                let opacity = model.starOpacity(index: index, at: t)
                #expect(opacity >= 0 && opacity <= DawnAmbienceModel.starMaxOpacity)
            }
        }
    }

    @Test("Each star fades out and comes back on its own period")
    func starOpacityIsPeriodic() {
        for (index, star) in model.stars.enumerated() {
            let a = model.starOpacity(index: index, at: 5)
            let b = model.starOpacity(index: index, at: 5 + star.period)
            #expect(abs(a - b) < 1e-9)
        }
    }

    @Test("Stars are not all in step")
    func starsAreOutOfPhase() {
        let opacities = model.stars.indices.map { model.starOpacity(index: $0, at: 2) }
        #expect(Set(opacities.map { ($0 * 100).rounded() }).count > 1)
    }

    @Test("Only a few stars, so the dawn sky stays calm")
    func fewStars() {
        #expect(model.stars.count <= 5)
    }

    @Test("Light beams stay very faint")
    func faintBeams() {
        #expect(DawnAmbienceModel.beamMaxOpacity <= 0.06)
    }

    @Test("Stars sit in the top quarter of the sky")
    func starsStayHigh() {
        for star in model.stars {
            #expect(star.x >= 0 && star.x <= 1)
            #expect(star.y >= 0 && star.y <= 0.25)
        }
    }

    // MARK: Cloud streaks

    @Test("A streak drifts right and re-enters from the left after leaving the sky")
    func streakWrapsAround() {
        for (index, streak) in model.streaks.enumerated() {
            let length = streak.length * sky.width
            for t in times {
                let x = model.streakX(index: index, at: t, width: sky.width)
                #expect(x >= -length && x <= sky.width)
            }
            let start = model.streakX(index: index, at: 0, width: sky.width)
            let later = model.streakX(index: index, at: 1, width: sky.width)
            let lap = model.streakX(index: index, at: streak.duration, width: sky.width)
            #expect(abs(start - lap) < 1e-6)
            // Either it moved right, or it just wrapped back to the left edge.
            #expect(later > start || later < start - sky.width / 2)
        }
    }

    // MARK: Birds

    @Test("Birds are hidden between flights")
    func birdsHiddenBetweenFlights() {
        let between = DawnAmbienceModel.birdFlightDuration + 1
        #expect(model.birdPosition(at: between, in: sky) == nil)
        #expect(model.birdPosition(at: DawnAmbienceModel.birdInterval - 0.5, in: sky) == nil)
    }

    @Test("During a flight the birds cross the sky from left to right")
    func birdsCrossTheSky() throws {
        let duration = DawnAmbienceModel.birdFlightDuration
        let start = try #require(model.birdPosition(at: 0.01, in: sky))
        let middle = try #require(model.birdPosition(at: duration / 2, in: sky))
        let end = try #require(model.birdPosition(at: duration - 0.01, in: sky))

        #expect(start.x < 0)
        #expect(middle.x > 0 && middle.x < sky.width)
        #expect(end.x > sky.width)
        #expect(middle.y > 0 && middle.y < sky.height)
        // The next flight repeats the same path.
        let next = try #require(model.birdPosition(at: DawnAmbienceModel.birdInterval + duration / 2, in: sky))
        #expect(abs(next.x - middle.x) < 1e-6)
    }

    @Test("Wing flap stays between -1 and 1")
    func wingFlapInRange() {
        for t in times {
            let flap = model.wingFlap(at: t)
            #expect(flap >= -1 && flap <= 1)
        }
    }

    // MARK: Beams

    @Test("Light beams sway at most 3 degrees and stay faint")
    func beamsStaySubtle() {
        for index in model.beams.indices {
            for t in times {
                let sway = model.beamSway(index: index, at: t)
                #expect(abs(sway) <= DawnAmbienceModel.beamMaxSway + 1e-9)
                let opacity = model.beamOpacity(index: index, at: t)
                #expect(opacity >= 0 && opacity <= DawnAmbienceModel.beamMaxOpacity)
            }
        }
    }
}
