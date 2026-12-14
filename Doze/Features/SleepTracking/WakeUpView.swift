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

    @Environment(\.scenePhase) private var scenePhase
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
        .sheet(isPresented: $isPickingBedTime) {
            BedTimeSheet(viewModel: viewModel)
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
    }

    private var content: some View {
        VStack(spacing: 0) {
            Text("Wake-up Time")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.dozeTextPrimary)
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
            Spacer(minLength: 0)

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
                .transition(.opacity)
            }

            Spacer(minLength: DozeSpacing.xl)

            CycleArcView(
                cycles: Binding(get: { viewModel.selectedCycles }, set: { viewModel.select(cycles: $0) }),
                range: (viewModel.availableCycles.first ?? 0)...(viewModel.availableCycles.last ?? 7),
                theme: .dawn,
                accessibilityHint: "wake up at \(viewModel.wakeUpTimeText)"
            )
            .frame(maxWidth: 300)
        }
        .animation(reduceMotion ? .dozeReduced : .dozeSmooth, value: viewModel.followsCurrentTime)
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

/// Hidden bedtime picker, opened by tapping the hero time.
private struct BedTimeSheet: View {
    let viewModel: WakeUpViewModel

    @Environment(\.dismiss) private var dismiss

    private var bedTimeBinding: Binding<Date> {
        Binding(get: { viewModel.bedTime }, set: { viewModel.setBedTime($0) })
    }

    var body: some View {
        VStack(spacing: DozeSpacing.l) {
            HStack {
                Button("Reset to now") {
                    viewModel.resetToNow()
                    dismiss()
                }
                .foregroundStyle(viewModel.followsCurrentTime ? .dozeTextTertiary : .dozeTextSecondary)
                .disabled(viewModel.followsCurrentTime)

                Spacer()

                Button("Done") { dismiss() }
                    .fontWeight(.semibold)
                    .foregroundStyle(.dozeAccent)
            }
            .frame(minHeight: 44)

            Text("When will you fall asleep?")
                .font(.headline)
                .foregroundStyle(.dozeTextPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)

            DatePicker("Bedtime", selection: bedTimeBinding, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
        }
        .padding(.horizontal, DozeSpacing.screenMargin)
        .padding(.top, DozeSpacing.l)
        .presentationDetents([.medium])
        .presentationBackground(.dozeBackground)
        .presentationCornerRadius(DozeRadius.l)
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
