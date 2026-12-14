//
//  WakeUpView.swift
//  Doze
//
//  Created by Gadiel Uicab on 08/11/26.
//

import SwiftUI

/// Home: "if I fall asleep now, when should I wake up?"
/// The hero is the wake-up time; sliding the cycle arc changes it. The label above
/// the time ("If you fall asleep now") is a quiet control that lets you pick another bedtime.
struct WakeUpView: View {
    @State private var viewModel = WakeUpViewModel()
    @State private var isPickingBedTime = false

    @Environment(\.scenePhase) private var scenePhase

    private var cyclesBinding: Binding<Int> {
        Binding(get: { viewModel.selectedCycles }, set: { viewModel.select(cycles: $0) })
    }

    private var cycleRange: ClosedRange<Int> {
        (viewModel.availableCycles.first ?? 3)...(viewModel.availableCycles.last ?? 7)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Text("Wake-up Time")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.dozeTextPrimary)
                    .padding(.top, DozeSpacing.s)

                Image("doze_sun_clouds_transparent")
                    .resizable()
                    .scaledToFit()
                    .containerRelativeFrame(.horizontal) { width, _ in width * 0.6 }
                    .padding(.top, DozeSpacing.l)
                    .accessibilityHidden(true)

                BedTimePromptButton(text: viewModel.bedTimePrompt) {
                    isPickingBedTime = true
                }
                .padding(.top, DozeSpacing.l)

                HeroTimeView(
                    time: viewModel.wakeUpTimeText,
                    subtitle: "\(viewModel.estimatedSleepText) of sleep",
                    animationValue: viewModel.wakeUpTime
                )

                CycleArcView(
                    cycles: cyclesBinding,
                    range: cycleRange,
                    accessibilityHint: "wake up at \(viewModel.wakeUpTimeText)"
                )
                .frame(maxWidth: 320)
                .padding(.top, DozeSpacing.xxl)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, DozeSpacing.screenMargin)
            .padding(.bottom, DozeSpacing.xl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background { Color.dozeCanvas.ignoresSafeArea() }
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
}

// MARK: - Subviews

/// Quiet label above the hero time; tapping it opens the bedtime picker.
private struct BedTimePromptButton: View {
    let text: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: DozeSpacing.xs) {
                Text(text)
                    .monospacedDigit()
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
            }
            .font(.subheadline)
            .foregroundStyle(.dozeTextSecondary)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Choose another bedtime")
    }
}

/// Hero time with a muted subtitle underneath.
struct HeroTimeView: View {
    let time: String
    let subtitle: String
    let animationValue: Date

    @ScaledMetric(relativeTo: .largeTitle) private var timeSize: CGFloat = 64
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: DozeSpacing.s) {
            Text(time)
                .font(.system(size: timeSize, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.dozeTextPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .contentTransition(.numericText())
                .animation(reduceMotion ? .dozeReduced : .dozeSnappy, value: animationValue)

            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.dozeTextSecondary)
        }
        .accessibilityElement(children: .combine)
    }
}

/// System sheet with a time wheel to pick a bedtime other than now.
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
            .font(.body)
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
