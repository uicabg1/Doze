//
//  NightAmbienceModelTests.swift
//  DozeTests
//

import Testing
import CoreGraphics
@testable import Doze

@MainActor
struct NightAmbienceModelTests {

    /// A sky (top of the screen down to the horizon) and the moon medallion inside it.
    struct Layout {
        let sky: CGSize
        let moon: CGRect
    }

    let model = NightAmbienceModel()
    /// iPhone Pro with a small medallion, a large one cut by the horizon, and a small phone.
    let layouts: [Layout] = [
        Layout(sky: CGSize(width: 402, height: 420), moon: CGRect(x: 72, y: 110, width: 258, height: 258)),
        Layout(sky: CGSize(width: 402, height: 400), moon: CGRect(x: 56, y: 100, width: 290, height: 290).offsetBy(dx: 0, dy: 40)),
        Layout(sky: CGSize(width: 375, height: 330), moon: CGRect(x: 70, y: 80, width: 235, height: 235)),
    ]
    /// A spread of times, including large ones like `timeIntervalSinceReferenceDate`.
    let times: [Double] = [0, 0.4, 3.7, 12.5, 26, 61.2, 300, 812_345_678.9]

    // MARK: Stars

    @Test("Few, small stars: the arc already adds up to 7")
    func fewSmallStars() {
        #expect((10...12).contains(model.stars.count))
        for star in model.stars {
            // Decision 11: one point bigger than at first, so they read on the dark sky.
            #expect(star.size >= 5 && star.size <= 8)
            #expect(star.x >= 0 && star.x <= 1 && star.y >= 0 && star.y <= 1)
        }
    }

    @Test("Stars twinkle without going out")
    func starOpacityInRange() {
        for index in model.stars.indices {
            for t in times {
                let opacity = model.starOpacity(index: index, at: t)
                #expect(opacity >= NightAmbienceModel.starMinOpacity - 1e-9)
                #expect(opacity <= NightAmbienceModel.starMaxOpacity + 1e-9)
            }
        }
        #expect(NightAmbienceModel.starMinOpacity == 0.38)
        #expect(NightAmbienceModel.starMaxOpacity == 0.93)
    }

    @Test("Each star twinkles on its own slow period")
    func starOpacityIsPeriodic() {
        for (index, star) in model.stars.enumerated() {
            #expect(star.period >= 6 && star.period <= 9)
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

    @Test("Without a moon, stars sit at their place in the sky")
    func positionsWithoutMoon() {
        let sky = CGSize(width: 400, height: 400)
        let positions = model.starPositions(in: sky, avoiding: nil)
        for (star, point) in zip(model.stars, positions) {
            #expect(abs(point.x - star.x * sky.width) < 1e-9)
            #expect(abs(point.y - star.y * sky.height) < 1e-9)
        }
    }

    @Test("No star touches the moon, and all stay above the horizon")
    func starsAvoidTheMoon() {
        for layout in layouts {
            let positions = model.starPositions(in: layout.sky, avoiding: layout.moon)
            #expect(positions.count == model.stars.count)
            let center = CGPoint(x: layout.moon.midX, y: layout.moon.midY)
            let radius = layout.moon.width / 2
            for (star, point) in zip(model.stars, positions) {
                let distance = hypot(point.x - center.x, point.y - center.y)
                #expect(distance >= radius + NightAmbienceModel.moonClearance + star.size / 2 - 1e-6)
                #expect(point.y >= 0 && point.y <= layout.sky.height - star.size / 2)
                #expect(point.x >= 0 && point.x <= layout.sky.width)
            }
        }
    }

    // MARK: Shooting stars

    @Test("No shooting star between passes")
    func hiddenBetweenPasses() {
        let sky = layouts[0].sky
        for start in NightAmbienceModel.shootingStarStarts {
            #expect(model.shootingStar(at: start + NightAmbienceModel.shootingStarDuration + 0.5, in: sky) == nil)
            #expect(model.shootingStar(at: start - 0.5, in: sky) == nil)
        }
    }

    @Test("Shooting stars are rare")
    func rare() {
        let passes = Double(NightAmbienceModel.shootingStarStarts.count)
        #expect(NightAmbienceModel.shootingStarPeriod / passes >= 12)
        #expect(NightAmbienceModel.shootingStarDuration <= 1.5)
    }

    @Test("A shooting star enters and leaves the frame, above the horizon")
    func crossesTheFrame() throws {
        let duration = NightAmbienceModel.shootingStarDuration
        for layout in layouts {
            let sky = layout.sky
            for start in NightAmbienceModel.shootingStarStarts {
                let first = try #require(model.shootingStar(at: start + 0.001, in: sky))
                let last = try #require(model.shootingStar(at: start + duration - 0.001, in: sky))
                #expect(first.head.x < 0 || first.head.x > sky.width)
                #expect(last.tail.x <= 0 + 1 || last.tail.x >= sky.width - 1)
                // Moves sideways and falls.
                #expect(abs(last.head.x - first.head.x) > sky.width)
                #expect(last.head.y > first.head.y)

                for step in 0...20 {
                    let t = start + duration * Double(step) / 20
                    guard let star = model.shootingStar(at: t, in: sky) else { continue }
                    #expect(star.head.y >= 0 && star.head.y < sky.height)
                    #expect(star.tail.y >= 0 && star.tail.y < sky.height)
                    #expect(star.opacity >= 0 && star.opacity <= NightAmbienceModel.shootingStarMaxOpacity)
                }
            }
        }
    }

    @Test("The passes repeat on a fixed schedule")
    func repeats() throws {
        let sky = layouts[0].sky
        let t = NightAmbienceModel.shootingStarStarts[1] + 0.5
        let a = try #require(model.shootingStar(at: t, in: sky))
        let b = try #require(model.shootingStar(at: t + NightAmbienceModel.shootingStarPeriod, in: sky))
        #expect(abs(a.head.x - b.head.x) < 1e-6)
        #expect(abs(a.head.y - b.head.y) < 1e-6)
    }
}
