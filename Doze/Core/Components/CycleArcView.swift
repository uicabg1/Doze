//
//  CycleArcView.swift
//  Doze
//
//  Created by Gadiel Uicab on 09/11/26.
//

import SwiftUI

/// Which sky the arc belongs to: the sun rises along it on Wake-up, the moon on Bedtime.
enum CycleArcTheme {
    case dawn
    case night
}

/// Semicircle slider for the number of sleep cycles: the path of the sun (or moon)
/// over the horizon. Its inside is a small window to the screen's sky, filling with
/// dawn light or night stars as cycles are added. Drag (or tap) along the arc;
/// the knob snaps to whole cycles.
struct CycleArcView: View {
    @Binding var cycles: Int
    /// Cycle counts the user can pick. The arc is full at `range.upperBound`.
    let range: ClosedRange<Int>
    var theme: CycleArcTheme = .dawn
    /// Spoken after the cycle count, e.g. "wake up at 6:45 AM".
    var accessibilityHint: String = ""

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize: CGFloat = 52
    @State private var isDragging = false

    private let lineWidth: CGFloat = 18
    /// The knob is a small medallion slightly wider than the stroke.
    private var knobSize: CGFloat { lineWidth + DozeSpacing.s }

    /// Quick while the finger moves, slow and calm otherwise (VoiceOver, external changes).
    private var motion: Animation {
        if reduceMotion { return .dozeReduced }
        return isDragging ? .dozeSnappy : .dozeGentle
    }

    var body: some View {
        GeometryReader { proxy in
            let arcRect = CGRect(origin: .zero, size: proxy.size).insetBy(dx: knobSize / 2, dy: knobSize / 2)
            let geometry = CycleArcGeometry(
                maxCycles: range.upperBound,
                center: CGPoint(x: arcRect.midX, y: arcRect.maxY),
                radius: min(arcRect.width / 2, arcRect.height)
            )
            let progress = geometry.progress(for: cycles)

            ZStack {
                SkyWindow(theme: theme, geometry: geometry, cycles: cycles, innerRadius: geometry.radius - lineWidth / 2)
                    .animation(reduceMotion ? .dozeReduced : .dozeSmooth, value: cycles)

                // The horizon the arc stands on, running a little past both ends.
                Rectangle()
                    .fill(.dozeStroke)
                    .frame(width: proxy.size.width + 2 * DozeSpacing.l, height: 1)
                    .position(x: proxy.size.width / 2, y: geometry.center.y)

                ZStack(alignment: .bottom) {
                    SemicircleArc()
                        .stroke(trackColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))

                    SemicircleArc()
                        .trim(from: 0, to: progress)
                        .stroke(progressGradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                        .animation(motion, value: cycles)

                    VStack(spacing: 0) {
                        Text(cycles, format: .number)
                            .font(.system(size: numberSize, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(numberColor)
                            .contentTransition(.numericText(value: Double(cycles)))
                            .animation(reduceMotion ? .dozeReduced : .dozeSnappy, value: cycles)
                        Text("CYCLES")
                            .font(.headline)
                            .tracking(1.5)
                            .foregroundStyle(.dozeTextSecondary)
                    }
                }
                .frame(width: arcRect.width, height: arcRect.height)
                .position(x: arcRect.midX, y: arcRect.midY)

                ArcKnob(theme: theme, size: knobSize, counterRotation: .degrees(-180 * progress))
                    .position(x: geometry.center.x - geometry.radius, y: geometry.center.y)
                    // Rotating around the arc's center keeps the knob on the arc while it animates.
                    .rotationEffect(
                        .degrees(180 * progress),
                        anchor: UnitPoint(x: geometry.center.x / proxy.size.width, y: geometry.center.y / proxy.size.height)
                    )
                    .animation(motion, value: cycles)
            }
            .contentShape(Rectangle())
            .gesture(dragGesture(geometry: geometry))
        }
        .aspectRatio(2, contentMode: .fit)
        .sensoryFeedback(trigger: cycles) { old, new in
            // A short night gets a warning instead of the usual tick.
            new < 4 && old >= 4 ? .warning : .selection
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sleep cycles")
        .accessibilityValue(accessibilityHint.isEmpty ? "\(cycles) cycles" : "\(cycles) cycles, \(accessibilityHint)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: cycles = min(cycles + 1, range.upperBound)
            case .decrement: cycles = max(cycles - 1, range.lowerBound)
            @unknown default: break
            }
        }
    }

    private var trackColor: Color {
        .dozeGoldMuted.opacity(theme == .dawn ? 0.35 : 0.25)
    }

    private var progressGradient: LinearGradient {
        let colors: [Color] = switch theme {
        case .dawn: [.dozeGoldLight, .dozeAccent, .dozeGoldDeep]
        case .night: [.dozeMoonGold, .dozeGoldDeep]
        }
        return LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing)
    }

    private var numberColor: Color {
        theme == .dawn ? .dozeAccent : .dozeMoonGold
    }

    private func dragGesture(geometry: CycleArcGeometry) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                isDragging = true
                let picked = geometry.cycles(at: value.location, in: range)
                if picked != cycles { cycles = picked }
            }
            .onEnded { _ in isDragging = false }
    }
}

// MARK: - Knob

/// A small medallion on the arc holding the sun or the moon.
private struct ArcKnob: View {
    let theme: CycleArcTheme
    let size: CGFloat
    /// Undoes the arc's rotation so the moon stays upright.
    let counterRotation: Angle

    var body: some View {
        ZStack {
            Circle().fill(.dozeCanvas)
            Circle().strokeBorder(theme == .dawn ? Color.dozeAccent : Color.dozeMoonGold, lineWidth: 1)
            switch theme {
            case .dawn:
                SunGlyph(size: size)
            case .night:
                MoonGlyph(size: size)
                    .rotationEffect(counterRotation)
            }
        }
        .frame(width: size, height: size)
        // A thin cut-out of background around the medallion, so the horizon and the
        // stroke stop just short of it instead of running through it at 0 and 7 cycles.
        .background {
            Circle()
                .fill(.dozeCanvas)
                .padding(-Self.cutOut)
        }
    }

    /// Gap left around the medallion, as on an engraving.
    private static let cutOut: CGFloat = 3
}

/// A tiny sun whose rays breathe slowly, like the illustration's.
private struct SunGlyph: View {
    let size: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if reduceMotion {
            glyph
        } else {
            glyph.phaseAnimator([1.0, 0.92]) { content, scale in
                content.scaleEffect(scale)
            } animation: { _ in
                .easeInOut(duration: 2)
            }
        }
    }

    private var glyph: some View {
        ZStack {
            SunRays(innerRadius: size * 0.27, outerRadius: size * 0.4)
                .stroke(.dozeGoldLight, style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
            Circle()
                .fill(.dozeAccent)
                .frame(width: size * 0.36, height: size * 0.36)
        }
    }
}

/// A tiny crescent that glimmers softly.
private struct MoonGlyph: View {
    let size: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if reduceMotion {
            glyph
        } else {
            glyph.phaseAnimator([1.0, 0.75]) { content, opacity in
                content.opacity(opacity)
            } animation: { _ in
                .easeInOut(duration: 2.5)
            }
        }
    }

    private var glyph: some View {
        Crescent()
            .fill(.dozeMoonGold)
            .frame(width: size * 0.55, height: size * 0.55)
    }
}

/// Eight short rays around the center.
private struct SunRays: Shape {
    let innerRadius: CGFloat
    let outerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()
        for index in 0..<8 {
            let angle = Angle.degrees(Double(index) * 45)
            path.move(to: EngravedShapes.point(from: center, angle: angle, distance: innerRadius))
            path.addLine(to: EngravedShapes.point(from: center, angle: angle, distance: outerRadius))
        }
        return path
    }
}

// MARK: - Sky window

/// The inside of the arc as a small piece of the screen's sky: dawn light that grows
/// with the cycles, or one star per cycle at night.
private struct SkyWindow: View {
    let theme: CycleArcTheme
    let geometry: CycleArcGeometry
    let cycles: Int
    let innerRadius: CGFloat

    var body: some View {
        switch theme {
        case .dawn:
            GeometryReader { proxy in
                let maxReach = CycleArcGeometry.dawnLightReachRange.upperBound
                Canvas { context, _ in
                    var dome = Path()
                    dome.move(to: geometry.center)
                    dome.addArc(center: geometry.center, radius: innerRadius, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
                    dome.closeSubpath()
                    context.fill(
                        dome,
                        with: .radialGradient(
                            Gradient(colors: [.dozeGoldLight, .dozeGoldLight.opacity(0)]),
                            center: geometry.center,
                            startRadius: 0,
                            endRadius: innerRadius * maxReach
                        )
                    )
                }
                // Drawn at full reach and scaled from the horizon's center, so the light
                // rises smoothly with the cycles (a Canvas redraw wouldn't animate).
                .scaleEffect(
                    geometry.dawnLightReach(for: cycles) / maxReach,
                    anchor: UnitPoint(x: geometry.center.x / proxy.size.width, y: geometry.center.y / proxy.size.height)
                )
                .opacity(geometry.dawnLightOpacity(for: cycles))
            }
            .allowsHitTesting(false)
        case .night:
            ZStack {
                // Only the active cycles get a star: the sky above already has plenty.
                ForEach(Array(geometry.nightStarPositions().enumerated()), id: \.offset) { index, point in
                    FourPointStar()
                        .fill(.dozeMoonGold)
                        .frame(width: 7, height: 7)
                        .position(point)
                        .opacity(index < cycles ? 0.8 : 0)
                }
            }
            .allowsHitTesting(false)
        }
    }
}

// MARK: - Arc

/// Upper half of a circle, drawn left to right over the top.
private struct SemicircleArc: Shape {
    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width / 2, rect.height)
        var path = Path()
        path.addArc(
            center: CGPoint(x: rect.midX, y: rect.maxY),
            radius: radius,
            startAngle: .degrees(180),
            endAngle: .degrees(360),
            clockwise: false
        )
        return path
    }
}

#Preview("Dawn") {
    @Previewable @State var cycles = 5
    CycleArcView(cycles: $cycles, range: 0...7, theme: .dawn)
        .frame(width: 300)
        .padding(DozeSpacing.screenMargin)
        .background(.dozeCanvas)
        .preferredColorScheme(.dark)
}

#Preview("Night") {
    @Previewable @State var cycles = 5
    CycleArcView(cycles: $cycles, range: 0...7, theme: .night)
        .frame(width: 300)
        .padding(DozeSpacing.screenMargin)
        .background(.dozeCanvas)
        .preferredColorScheme(.dark)
}
