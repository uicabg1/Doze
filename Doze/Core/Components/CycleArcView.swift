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
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize: CGFloat = 44

    private let lineWidth: CGFloat = 22
    /// The knob sits inside the stroke, like the end of an Activity ring.
    private var knobSize: CGFloat { lineWidth - DozeSpacing.s }

    private var progress: Double {
        Double(cycles) / Double(range.upperBound)
    }

    private var motion: Animation { reduceMotion ? .dozeReduced : .dozeGentle }

    var body: some View {
        GeometryReader { proxy in
            let inset = lineWidth / 2
            let arcRect = CGRect(origin: .zero, size: proxy.size).insetBy(dx: inset, dy: inset)

            ZStack(alignment: .bottom) {
                SemicircleArc()
                    .stroke(.dozeGoldMuted.opacity(0.35), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))

                SemicircleArc()
                    .trim(from: 0, to: progress)
                    .stroke(
                        LinearGradient(
                            colors: [.dozeGoldLight, .dozeAccent, .dozeGoldDeep],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                    .animation(motion, value: cycles)

                VStack(spacing: 0) {
                    Text(cycles, format: .number)
                        .font(.system(size: numberSize, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.dozeAccent)
                        .contentTransition(.numericText(value: Double(cycles)))
                        .animation(reduceMotion ? .dozeReduced : .dozeSnappy, value: cycles)
                    Text("CYCLES")
                        .font(.caption.weight(.semibold))
                        .tracking(1.5)
                        .foregroundStyle(.dozeTextSecondary)
                }
            }
            .frame(width: arcRect.width, height: arcRect.height)
            .position(x: arcRect.midX, y: arcRect.midY)
            .overlay {
                ArcKnob(size: knobSize, radius: min(arcRect.width / 2, arcRect.height), center: CGPoint(x: arcRect.midX, y: arcRect.maxY))
                    // Rotating around the arc's center keeps the knob on the arc while it animates.
                    .rotationEffect(.degrees(180 * progress), anchor: UnitPoint(x: arcRect.midX / proxy.size.width, y: arcRect.maxY / proxy.size.height))
                    .animation(motion, value: cycles)
            }
            .contentShape(Rectangle())
            .gesture(dragGesture(center: CGPoint(x: arcRect.midX, y: arcRect.maxY)))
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

/// Flat knob drawn at the arc's left end; the parent rotates it into place.
private struct ArcKnob: View {
    let size: CGFloat
    let radius: CGFloat
    let center: CGPoint

    var body: some View {
        Circle()
            .fill(.dozeTextPrimary)
            .frame(width: size, height: size)
            .position(x: center.x - radius, y: center.y)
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
