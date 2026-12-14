//
//  DawnAmbience.swift
//  Doze
//

import SwiftUI

/// The Wake-up sky, alive: the last stars going out, thin cloud lines drifting
/// and, now and then, a trio of birds crossing. Part of the hero illustration.
/// Still with Reduce Motion and paused while the app isn't active.
struct DawnAmbience: View {
    private let model = DawnAmbienceModel()

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || scenePhase != .active)) { timeline in
            let time = reduceMotion ? AmbienceTime.still : timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                // The sky is the top half of the screen, behind the sun.
                let sky = CGSize(width: size.width, height: size.height * 0.5)
                drawStreaks(in: &context, sky: sky, time: time)
                drawStars(in: &context, sky: sky, time: time)
                if !reduceMotion {
                    drawBirds(in: &context, sky: sky, time: time)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func drawStars(in context: inout GraphicsContext, sky: CGSize, time: Double) {
        for (index, star) in model.stars.enumerated() {
            let center = CGPoint(x: star.x * sky.width, y: star.y * sky.height)
            let path = AmbienceShapes.fourPointStar(center: center, radius: star.size / 2)
            context.fill(path, with: .color(.dozeGoldLight.opacity(model.starOpacity(index: index, at: time))))
        }
    }

    private func drawStreaks(in context: inout GraphicsContext, sky: CGSize, time: Double) {
        for (index, streak) in model.streaks.enumerated() {
            let x = model.streakX(index: index, at: time, width: sky.width)
            let y = streak.y * sky.height
            var path = Path()
            path.move(to: CGPoint(x: x, y: y))
            path.addLine(to: CGPoint(x: x + streak.length * sky.width, y: y))
            context.stroke(path, with: .color(.dozeGoldLight.opacity(streak.opacity)), lineWidth: 1)
        }
    }

    private func drawBirds(in context: inout GraphicsContext, sky: CGSize, time: Double) {
        guard let lead = model.birdPosition(at: time, in: sky) else { return }
        // Leader in front, two followers slightly behind, each out of step.
        let flock: [(dx: Double, dy: Double, scale: Double, delay: Double)] = [
            (0, 0, 1, 0),
            (-22, 9, 0.85, 0.25),
            (-38, -5, 0.75, 0.5),
        ]
        for bird in flock {
            let center = CGPoint(x: lead.x + bird.dx, y: lead.y + bird.dy)
            let wing = model.wingFlap(at: time - bird.delay)
            let path = AmbienceShapes.bird(center: center, span: 7 * bird.scale, lift: 3 * wing)
            context.stroke(
                path,
                with: .color(.dozeGoldLight.opacity(0.7)),
                style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round)
            )
        }
    }
}

/// Faint rays of light leaving the sun, drawn behind the sun illustration.
struct SunBeams: View {
    /// Center of the sun's disc, as a fraction of the view's size.
    let center: UnitPoint

    private let model = DawnAmbienceModel()

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || scenePhase != .active)) { timeline in
            let time = reduceMotion ? AmbienceTime.still : timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                let origin = CGPoint(x: center.x * size.width, y: center.y * size.height)
                for (index, beam) in model.beams.enumerated() {
                    let angle = Angle.degrees(beam.angle + model.beamSway(index: index, at: time))
                    let length = beam.length * size.width
                    let path = AmbienceShapes.wedge(from: origin, angle: angle, length: length, spread: .degrees(5))
                    let tip = AmbienceShapes.point(from: origin, angle: angle, distance: length)
                    let opacity = model.beamOpacity(index: index, at: time)
                    context.fill(
                        path,
                        with: .linearGradient(
                            Gradient(colors: [.dozeGoldLight.opacity(opacity), .dozeGoldLight.opacity(0)]),
                            startPoint: origin,
                            endPoint: tip
                        )
                    )
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private enum AmbienceTime {
    /// Moment drawn when Reduce Motion is on: most stars visible, beams at rest.
    static let still = 1.5
}

private enum AmbienceShapes {
    /// Point at `distance` from `origin`; angle 0 points straight up.
    static func point(from origin: CGPoint, angle: Angle, distance: Double) -> CGPoint {
        CGPoint(
            x: origin.x + sin(angle.radians) * distance,
            y: origin.y - cos(angle.radians) * distance
        )
    }

    /// Engraving-style star: four long points with a narrow waist.
    static func fourPointStar(center: CGPoint, radius: Double) -> Path {
        let waist = radius * 0.28
        var path = Path()
        for step in 0..<8 {
            let distance = step.isMultiple(of: 2) ? radius : waist
            let angle = Angle.degrees(Double(step) * 45)
            let point = point(from: center, angle: angle, distance: distance)
            if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }

    /// A bird seen from afar: two thin curved strokes meeting in a "v".
    static func bird(center: CGPoint, span: Double, lift: Double) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: center.x - span, y: center.y - lift))
        path.addQuadCurve(to: center, control: CGPoint(x: center.x - span * 0.45, y: center.y - lift - 2))
        path.addQuadCurve(
            to: CGPoint(x: center.x + span, y: center.y - lift),
            control: CGPoint(x: center.x + span * 0.45, y: center.y - lift - 2)
        )
        return path
    }

    /// Narrow triangle from `origin` along `angle`.
    static func wedge(from origin: CGPoint, angle: Angle, length: Double, spread: Angle) -> Path {
        var path = Path()
        path.move(to: origin)
        path.addLine(to: point(from: origin, angle: angle - spread / 2, distance: length))
        path.addLine(to: point(from: origin, angle: angle + spread / 2, distance: length))
        path.closeSubpath()
        return path
    }
}

#Preview {
    ZStack {
        SkyBackground(kind: .dawn)
        DawnAmbience()
    }
}
