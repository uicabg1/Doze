//
//  HeroTimeView.swift
//  Doze
//

import SwiftUI

/// The screen's hero time. Hidden shortcuts: each part can be swiped up or down (the hour
/// and minutes step, AM/PM flips; up is positive), and tapping the time calls `onTap`.
struct HeroTimeView: View {
    let hour: String
    let minute: String
    let period: String?
    /// Full time for VoiceOver, e.g. "6:45 AM".
    let accessibilityTime: String
    /// What the time is, for VoiceOver.
    var accessibilityName = "Wake-up time"
    /// What the hidden shortcuts do, for VoiceOver.
    var accessibilityHintText = "Double-tap to pick a bedtime. Swipe up or down to change it by 5 minutes"
    var onHourSwipe: (Int) -> Void = { _ in }
    var onMinuteSwipe: (Int) -> Void = { _ in }
    var onPeriodSwipe: (Int) -> Void = { _ in }
    /// Tapping the time (hidden shortcut), e.g. to open a picker.
    var onTap: () -> Void = {}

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
        .font(.system(size: timeSize, weight: .semibold))
        .monospacedDigit()
        .foregroundStyle(.dozeTextPrimary)
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .contentTransition(.numericText())
        .animation(reduceMotion ? .dozeReduced : .dozeSnappy, value: "\(hour):\(minute)\(period ?? "")")
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityName)
        .accessibilityValue(accessibilityTime)
        .accessibilityHint(accessibilityHintText)
        .accessibilityAction(.default, onTap)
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

extension View {
    /// Vertical swipe in whole steps (up is positive), the hidden gesture of every hero number.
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
