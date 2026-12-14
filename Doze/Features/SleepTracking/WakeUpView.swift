//
//  WakeUpView.swift
//  Doze
//
//  Created by Gadiel Uicab on 08/11/26.
//

import SwiftUI

/// Home: "if I fall asleep now, when should I wake up?"
/// The hero is the wake-up time; sliding the cycle arc changes it. Swiping the time's
/// hour, minutes or AM/PM (hidden shortcut) moves the bedtime away from "now".
struct WakeUpView: View {
    @State private var viewModel = WakeUpViewModel()
    /// Bumped on every swipe step so the haptic fires only for user input, not clock refreshes.
    @State private var swipeSteps = 0

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // Fill the screen when everything fits; scroll only at large text sizes.
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .background { Color.dozeCanvas.ignoresSafeArea() }
        .sensoryFeedback(.selection, trigger: swipeSteps)
        .task(id: viewModel.followsCurrentTime) {
            // While the bedtime is "now", keep the result in step with the clock.
            guard viewModel.followsCurrentTime else { return }
            while !Task.isCancelled {
                viewModel.refresh()
                try? await Task.sleep(for: .seconds(30))
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { viewModel.refresh() }
        }
    }

    private var content: some View {
        VStack(spacing: 0) {
            Text("Wake-up Time")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.dozeTextPrimary)
                .padding(.top, DozeSpacing.s)

            SunIllustration()
                .padding(.top, DozeSpacing.l)

            let parts = viewModel.wakeUpTimeParts
            HeroTimeView(
                hour: parts.hour,
                minute: parts.minute,
                period: parts.period,
                accessibilityTime: viewModel.wakeUpTimeText,
                onHourSwipe: { shift(by: $0 * 60) },
                onMinuteSwipe: { shift(by: $0 * 5) },
                onPeriodSwipe: { shift(by: $0 * 12 * 60) }
            )
            .padding(.top, DozeSpacing.xs)

            Text("Estimated sleep · \(viewModel.estimatedSleepText)")
                .font(.body)
                .foregroundStyle(.dozeTextSecondary)
                .padding(.top, DozeSpacing.s)

            ResetToNowButton(isVisible: !viewModel.followsCurrentTime, bedTime: viewModel.bedTimeText) {
                withAnimation(reduceMotion ? .dozeReduced : .dozeSmooth) { viewModel.resetToNow() }
            }

            Spacer(minLength: DozeSpacing.xl)

            CycleArcView(
                cycles: Binding(get: { viewModel.selectedCycles }, set: { viewModel.select(cycles: $0) }),
                range: (viewModel.availableCycles.first ?? 0)...(viewModel.availableCycles.last ?? 7),
                accessibilityHint: "wake up at \(viewModel.wakeUpTimeText)"
            )
            .frame(maxWidth: 300)
        }
        .padding(.horizontal, DozeSpacing.screenMargin)
        .padding(.bottom, DozeSpacing.xl)
    }

    private func shift(by minutes: Int) {
        viewModel.shiftBedTime(byMinutes: minutes)
        swipeSteps += 1
    }
}

// MARK: - Subviews

/// The sun with all its rays and a short band of clouds (as in the wireframe),
/// slightly zoomed and fading into the canvas at the bottom.
private struct SunIllustration: View {
    /// How much larger than the frame the image is drawn.
    private let zoom: CGFloat = 1.0
    /// Visible band of the source image, as fractions of its height
    /// (the sun's disc spans roughly 0.25–0.56 in the PNG).
    private let cropTop: CGFloat = 0.02
    private let cropBottom: CGFloat = 0.75

    var body: some View {
        Color.clear
            .aspectRatio(1 / ((cropBottom - cropTop) * zoom), contentMode: .fit)
            .overlay {
                GeometryReader { proxy in
                    let side = proxy.size.width * zoom
                    Image("doze_sun_clouds_transparent")
                        .resizable()
                        .scaledToFit()
                        .frame(width: side, height: side)
                        .position(x: proxy.size.width / 2, y: side / 2 - cropTop * side)
                }
            }
            .clipped()
            .mask {
                LinearGradient(
                    stops: [.init(color: .black, location: 0.8), .init(color: .clear, location: 1)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .containerRelativeFrame(.horizontal) { width, _ in width - 2 * DozeSpacing.screenMargin }
            .accessibilityHidden(true)
    }
}

/// Quiet way back to "now"; it keeps its space so the layout doesn't jump.
private struct ResetToNowButton: View {
    let isVisible: Bool
    let bedTime: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: DozeSpacing.xs) {
                Text("Falling asleep at \(bedTime)")
                    .foregroundStyle(.dozeTextTertiary)
                Text("Reset")
                    .fontWeight(.semibold)
                    .foregroundStyle(.dozeAccent)
            }
            .font(.footnote)
            .monospacedDigit()
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isVisible ? 1 : 0)
        .disabled(!isVisible)
        .accessibilityHidden(!isVisible)
        .accessibilityLabel("Reset bedtime to now")
    }
}

#Preview {
    WakeUpView()
        .preferredColorScheme(.dark)
}

#Preview("Accessibility 3") {
    WakeUpView()
        .environment(\.dynamicTypeSize, .accessibility3)
        .preferredColorScheme(.dark)
}
