//
//  HeroTimeView.swift
//  Doze
//

import SwiftUI

/// The screen's hero time. Each part can be swiped up or down (a hidden shortcut):
/// the hour and minutes step, AM/PM flips. Swipes report signed steps; up is positive.
struct HeroTimeView: View {
    let hour: String
    let minute: String
    let period: String?
    /// Full time for VoiceOver, e.g. "6:45 AM".
    let accessibilityTime: String
    var onHourSwipe: (Int) -> Void = { _ in }
    var onMinuteSwipe: (Int) -> Void = { _ in }
    var onPeriodSwipe: (Int) -> Void = { _ in }

    @ScaledMetric(relativeTo: .largeTitle) private var timeSize: CGFloat = 64
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(hour)
                .swipeSteps(onStep: onHourSwipe)
            Text(":")
            Text(minute)
                .swipeSteps(onStep: onMinuteSwipe)
            if let period {
                Text(" ")
                Text(period)
                    .swipeSteps(stepLength: DozeSpacing.xxxl, onStep: onPeriodSwipe)
            }
        }
        .font(.system(size: timeSize, weight: .semibold, design: .rounded))
        .monospacedDigit()
        .foregroundStyle(.dozeTextPrimary)
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .contentTransition(.numericText())
        .animation(reduceMotion ? .dozeReduced : .dozeSnappy, value: "\(hour):\(minute)\(period ?? "")")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Wake-up time")
        .accessibilityValue(accessibilityTime)
        .accessibilityHint("Swipe up or down to change the bedtime by 5 minutes")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: onMinuteSwipe(1)
            case .decrement: onMinuteSwipe(-1)
            @unknown default: break
            }
        }
    }
}

/// Turns vertical drags into whole steps: one step every `stepLength` points.
private struct SwipeSteps: ViewModifier {
    let stepLength: CGFloat
    let onStep: (Int) -> Void

    @State private var appliedSteps = 0

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: DozeSpacing.s)
                    .onChanged { value in
                        let steps = Int((-value.translation.height / stepLength).rounded(.towardZero))
                        guard steps != appliedSteps else { return }
                        onStep(steps - appliedSteps)
                        appliedSteps = steps
                    }
                    .onEnded { _ in appliedSteps = 0 }
            )
    }
}

private extension View {
    func swipeSteps(stepLength: CGFloat = DozeSpacing.xl, onStep: @escaping (Int) -> Void) -> some View {
        modifier(SwipeSteps(stepLength: stepLength, onStep: onStep))
    }
}

#Preview {
    HeroTimeView(hour: "6", minute: "45", period: "AM", accessibilityTime: "6:45 AM")
        .padding(DozeSpacing.screenMargin)
        .background(.dozeCanvas)
        .preferredColorScheme(.dark)
}
