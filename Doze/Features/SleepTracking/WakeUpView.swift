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
    @State private var isPickingBedTime = false
    @State private var alarm = AlarmControlModel()

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.isPageVisible) private var isPageVisible
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // Fill the screen when everything fits; scroll only at large text sizes.
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .background {
            ZStack {
                SkyBackground(kind: .dawn)
                DawnAmbience()
            }
        }
        .sensoryFeedback(.selection, trigger: swipeSteps)
        #if DEBUG
        .task { if isPageVisible { alarm.applyLaunchPreview(viewModel.alarmPlan) } }
        .task { if let bedTime = DebugLaunch.wakeUpBedTime { viewModel.setBedTime(bedTime) } }
        #endif
        .sheet(isPresented: $isPickingBedTime) {
            TimeWheelSheet(
                title: "When will you fall asleep?",
                label: "Bedtime",
                selection: Binding(get: { viewModel.bedTime }, set: { viewModel.setBedTime($0) }),
                secondaryAction: .init(title: "Reset to now", isEnabled: !viewModel.followsCurrentTime) {
                    viewModel.resetToNow()
                }
            )
        }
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
        // A new plan in Settings becomes the cycles the arc shows.
        .onChange(of: viewModel.planCycles) { _, cycles in
            viewModel.select(cycles: cycles)
        }
    }

    private var content: some View {
        VStack(spacing: 0) {
            Text("Wake-up Time")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.dozeTextPrimary)
                .multilineTextAlignment(.center)
                // Room for the bell on the right, kept on both sides so the title stays centered.
                .padding(.horizontal, 44)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .trailing) {
                    AlarmBell(model: alarm, theme: .dawn, plan: viewModel.alarmPlan)
                }
                .padding(.top, DozeSpacing.s)

            SunIllustration()
                .padding(.top, DozeSpacing.l)

            // Engraved horizon: a straight line grounding the sun and clouds.
            Rectangle()
                .fill(.dozeStroke)
                .frame(height: 1)
                .accessibilityHidden(true)

            // Equal spacers keep the time block centered between sun and arc. When the
            // Reset line appears the block grows, so the time rises a little to make room.
            Spacer(minLength: DozeSpacing.l)

            HeroLabel("SET YOUR ALARM FOR")

            let parts = viewModel.wakeUpTimeParts
            HeroTimeView(
                hour: parts.hour,
                minute: parts.minute,
                period: parts.period,
                accessibilityTime: viewModel.wakeUpTimeText,
                onHourSwipe: { shift(by: $0 * 60) },
                onMinuteSwipe: { shift(by: $0 * 5) },
                onPeriodSwipe: { shift(by: $0 * 12 * 60) },
                onTap: { isPickingBedTime = true }
            )
            .padding(.top, DozeSpacing.xs)

            Text("Estimated sleep · \(viewModel.estimatedSleepText)")
                .font(.body)
                .foregroundStyle(.dozeTextSecondary)
                .padding(.top, DozeSpacing.s)

            if !viewModel.followsCurrentTime {
                ResetToNowButton(bedTime: viewModel.bedTimeText) {
                    withAnimation(reduceMotion ? .dozeReduced : .dozeSmooth) { viewModel.resetToNow() }
                }
                // Count only the visible text in the layout, so the block stays optically
                // centered; the 44 pt touch area still overflows into the spacers.
                .padding(.vertical, -DozeSpacing.m)
                .padding(.top, DozeSpacing.s)
                .transition(.opacity)
            }

            Spacer(minLength: DozeSpacing.l)

            CycleArcView(
                cycles: Binding(get: { viewModel.selectedCycles }, set: { viewModel.select(cycles: $0) }),
                range: (viewModel.availableCycles.first ?? 0)...(viewModel.availableCycles.last ?? 7),
                theme: .dawn,
                accessibilityHint: "wake up at \(viewModel.wakeUpTimeText)"
            )
            .frame(maxWidth: 300)

            // Confirms the alarm for a few seconds, pushing the screen up while it shows.
            if alarm.toast != nil {
                AlarmToast(model: alarm, theme: .dawn)
                    .padding(.top, DozeSpacing.m)
                    .transition(.alarmToast)
            }
        }
        .animation(reduceMotion ? .dozeReduced : .dozeSmooth, value: viewModel.followsCurrentTime)
        .animation(reduceMotion ? .dozeReduced : .dozeSmooth, value: alarm.toast)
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
    /// Center of the sun's disc in the source image, as a fraction of its height.
    private let discCenter: CGFloat = 0.405

    var body: some View {
        Color.clear
            .aspectRatio(1 / ((cropBottom - cropTop) * zoom), contentMode: .fit)
            .background {
                SunBeams(center: UnitPoint(x: 0.5, y: (discCenter - cropTop) / (cropBottom - cropTop)))
            }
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

/// Quiet way back to "now", shown only while the bedtime was changed.
private struct ResetToNowButton: View {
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
