//
//  CycleArcView.swift
//  Doze
//
//  Created by Gadiel Uicab on 09/11/26.
//

import SwiftUI

/// Gold semicircle slider for the number of sleep cycles.
/// Drag (or tap) along the arc to pick a value; the knob snaps to whole cycles.
struct CycleArcView: View {
    @Binding var cycles: Int
    /// Cycle counts the user can pick. The arc is full at `range.upperBound`.
    let range: ClosedRange<Int>
    /// Spoken after the cycle count, e.g. "wake up at 6:45 AM".
    var accessibilityHint: String = ""

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize: CGFloat = 52

    private let lineWidth: CGFloat = 14
    /// The needle crosses the stroke, sticking out 4 pt on each side.
    private var needleLength: CGFloat { lineWidth + DozeSpacing.s }
    /// Gap between the stroke and the engraved cycle marks.
    private let tickGap: CGFloat = DozeSpacing.xs
    private let tickLength: CGFloat = DozeSpacing.s

    private var progress: Double {
        Double(cycles) / Double(range.upperBound)
    }

    private var motion: Animation { reduceMotion ? .dozeReduced : .dozeGentle }

    var body: some View {
        GeometryReader { proxy in
            // Leave room outside the stroke for the cycle marks.
            let inset = lineWidth / 2 + tickGap + tickLength
            let arcRect = CGRect(origin: .zero, size: proxy.size).insetBy(dx: inset, dy: inset)
            let center = CGPoint(x: arcRect.midX, y: arcRect.maxY)
            let radius = min(arcRect.width / 2, arcRect.height)

            ZStack(alignment: .bottom) {
                SemicircleArc()
                    .stroke(.dozeGoldMuted.opacity(0.35), style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))

                SemicircleArc()
                    .trim(from: 0, to: progress)
                    .stroke(
                        LinearGradient(
                            colors: [.dozeGoldLight, .dozeAccent, .dozeGoldDeep],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt)
                    )
                    .animation(motion, value: cycles)

                VStack(spacing: 0) {
                    Text(cycles, format: .number)
                        .font(.system(size: numberSize, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(.dozeAccent)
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
            .background {
                ArcTicks(
                    count: range.upperBound,
                    center: center,
                    innerRadius: radius + lineWidth / 2 + tickGap,
                    length: tickLength
                )
                .stroke(.dozeGoldMuted, lineWidth: 1)
            }
            .overlay {
                ArcNeedle(length: needleLength, radius: radius, center: center)
                    // Rotating around the arc's center keeps the needle on the arc while it animates.
                    .rotationEffect(.degrees(180 * progress), anchor: UnitPoint(x: center.x / proxy.size.width, y: center.y / proxy.size.height))
                    .animation(motion, value: cycles)
            }
            .contentShape(Rectangle())
            .gesture(dragGesture(center: center))
        }
        .aspectRatio(2, contentMode: .fit)
        .sensoryFeedback(.selection, trigger: cycles)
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

    /// Maps the finger's angle around the arc's center to a whole cycle count.
    private func dragGesture(center: CGPoint) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let dx = value.location.x - center.x
                let dy = center.y - value.location.y
                // 0 at the left end of the arc, 1 at the right end.
                let angle = atan2(max(dy, 0), dx)
                let fraction = 1 - angle / .pi
                let raw = Int((fraction * Double(range.upperBound)).rounded())
                let clamped = min(max(raw, range.lowerBound), range.upperBound)
                if clamped != cycles { cycles = clamped }
            }
    }
}

/// Straight needle across the stroke, drawn at the arc's left end; the parent rotates it into place.
private struct ArcNeedle: View {
    let length: CGFloat
    let radius: CGFloat
    let center: CGPoint

    var body: some View {
        Rectangle()
            .fill(.dozeTextPrimary)
            .frame(width: length, height: 2)
            .position(x: center.x - radius, y: center.y)
    }
}

/// Engraved radial marks just outside the arc, one per cycle from 0 to `count`.
private struct ArcTicks: Shape {
    let count: Int
    let center: CGPoint
    let innerRadius: CGFloat
    let length: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard count > 0 else { return path }
        for index in 0...count {
            // From the left end (180°) over the top to the right end (0°).
            let angle = Double.pi * (1 - Double(index) / Double(count))
            let direction = CGPoint(x: cos(angle), y: -sin(angle))
            path.move(to: CGPoint(x: center.x + direction.x * innerRadius, y: center.y + direction.y * innerRadius))
            path.addLine(to: CGPoint(
                x: center.x + direction.x * (innerRadius + length),
                y: center.y + direction.y * (innerRadius + length)
            ))
        }
        return path
    }
}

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

#Preview {
    @Previewable @State var cycles = 5
    CycleArcView(cycles: $cycles, range: 3...7)
        .frame(width: 280)
        .padding(DozeSpacing.screenMargin)
        .background(.dozeCanvas)
        .preferredColorScheme(.dark)
}
