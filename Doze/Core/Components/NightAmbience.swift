//
//  NightAmbience.swift
//  Doze
//

import SwiftUI

/// The Bedtime sky, alive: a few stars twinkling out of step and, now and then, a
/// shooting star crossing the frame behind the moon. Part of the hero illustration.
/// No glow: the moon stays the brightest thing in the sky.
/// Still (and without shooting stars) with Reduce Motion; paused while the app isn't active.
struct NightAmbience: View {
    /// The moon medallion's full circle and the horizon's height, in global coordinates.
    /// Stars keep clear of the moon and everything stays above the horizon.
    var moon: CGRect?
    var horizonY: CGFloat?

    private let model = NightAmbienceModel()

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.isPageVisible) private var isPageVisible

    var body: some View {
        GeometryReader { proxy in
            let origin = proxy.frame(in: .global).origin
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: isPaused)) { timeline in
                let time = frozenTime ?? timeline.date.timeIntervalSinceReferenceDate
                Canvas { context, size in
                    let skyHeight = horizonY.map { $0 - origin.y } ?? size.height * 0.5
                    let sky = CGSize(width: size.width, height: max(skyHeight, 0))
                    let localMoon = moon?.offsetBy(dx: -origin.x, dy: -origin.y)
                    drawStars(in: &context, sky: sky, moon: localMoon, time: time)
                    if !reduceMotion {
                        drawShootingStar(in: &context, sky: sky, time: time)
                    }
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var isPaused: Bool {
        reduceMotion || scenePhase != .active || !isPageVisible || frozenTime != nil
    }

    /// A fixed moment: with Reduce Motion, or set from a debug launch argument for screenshots.
    private var frozenTime: Double? {
        #if DEBUG
        if let time = DebugLaunch.ambienceTime { return time }
        #endif
        return reduceMotion ? NightAmbienceTime.still : nil
    }

    private func drawStars(in context: inout GraphicsContext, sky: CGSize, moon: CGRect?, time: Double) {
        let positions = model.starPositions(in: sky, avoiding: moon)
        for (index, star) in model.stars.enumerated() {
            let path = EngravedShapes.fourPointStar(center: positions[index], radius: star.size / 2)
            context.fill(path, with: .color(.dozeMoonGold.opacity(model.starOpacity(index: index, at: time))))
        }
    }

    private func drawShootingStar(in context: inout GraphicsContext, sky: CGSize, time: Double) {
        guard let star = model.shootingStar(at: time, in: sky) else { return }
        var path = Path()
        path.move(to: star.tail)
        path.addLine(to: star.head)
        // A thin line that is brightest at its head and fades out along the tail.
        context.stroke(
            path,
            with: .linearGradient(
                Gradient(colors: [.dozeMoonGold.opacity(0), .dozeMoonGold.opacity(star.opacity)]),
                startPoint: star.tail,
                endPoint: star.head
            ),
            style: StrokeStyle(lineWidth: 1.2, lineCap: .round)
        )
    }
}

private enum NightAmbienceTime {
    /// Moment drawn when Reduce Motion is on: stars at a mix of brightnesses.
    static let still = 2.0
}

#if DEBUG
/// Launch arguments used only to take comparable screenshots.
enum DebugLaunch {
    /// `-ambienceTime <seconds>` freezes the animated skies at that moment.
    static let ambienceTime: Double? = value(after: "-ambienceTime").flatMap(Double.init)

    /// `-wakeUpBedTime HH:mm` makes Wake-up plan from that bedtime instead of now.
    static let wakeUpBedTime: Date? = value(after: "-wakeUpBedTime").flatMap { text in
        let parts = text.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return nil }
        return Calendar.current.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: .now)
    }

    static func value(after flag: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: flag), index + 1 < args.count else { return nil }
        return args[index + 1]
    }
}
#endif

#Preview {
    ZStack {
        SkyBackground(kind: .night)
        NightAmbience()
    }
}
