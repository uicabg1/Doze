//
//  BedTimeView.swift
//  Doze
//
//  Created by Gadiel Uicab on 08/11/26.
//

import SwiftUI

/// "If I want to wake up at X, when should I go to bed?" The night twin of Wake-up.
/// The hero is what you set, the wake-up time: swipe its hour, minutes or AM/PM, or tap it
/// for a wheel. The answer, "Go to bed at …", sits under it and follows the cycle arc.
struct BedTimeView: View {
    @State private var viewModel = BedTimeViewModel()
    /// Bumped on every swipe step so the haptic fires only for user input, not clock refreshes.
    @State private var swipeSteps = 0
    @State private var isPickingWakeUpTime = false
    @State private var alarm = AlarmControlModel()
    /// The moon's full circle, in global coordinates, so the sky's stars keep clear of it.
    @State private var moonFrame: CGRect?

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
                SkyBackground(kind: .night)
                NightAmbience(moon: moonFrame, horizonY: moonFrame.map { $0.minY + MoonIllustration.visibleHeight(for: $0.width) })
            }
        }
        .sensoryFeedback(.selection, trigger: swipeSteps)
        #if DEBUG
        .task { if isPageVisible { alarm.applyLaunchPreview(viewModel.alarmPlan) } }
        #endif
        .sheet(isPresented: $isPickingWakeUpTime) {
            TimeWheelSheet(
                title: "When do you want to wake up?",
                label: "Wake-up time",
                selection: Binding(get: { viewModel.wakeUpTime }, set: { viewModel.setWakeUpTime($0) })
            )
        }
        .task {
            // Keep "already past" and the next wake-up in step with the clock.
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
            Text("Bedtime")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.dozeTextPrimary)
                .multilineTextAlignment(.center)
                // Room for the bell on the right, kept on both sides so the title stays centered.
                .padding(.horizontal, 44)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .trailing) {
                    AlarmBell(model: alarm, theme: .night, plan: viewModel.alarmPlan)
                }
                .padding(.top, DozeSpacing.s)

            MoonIllustration()
                .padding(.top, DozeSpacing.l)
                .onGeometryChange(for: CGRect.self) { proxy in
                    let frame = proxy.frame(in: .global)
                    // The medallion is a full circle even where the horizon cuts it.
                    return CGRect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.width)
                } action: { moonFrame = $0 }

            // Engraved horizon, as on Wake-up: a straight line grounding the moon.
            Rectangle()
                .fill(.dozeStroke)
                .frame(height: 1)
                .accessibilityHidden(true)

            Spacer(minLength: DozeSpacing.l)

            // What you set is the hero (the wake-up time); the answer sits right under it.
            HeroLabel("WAKE UP AT")

            let parts = viewModel.wakeUpTimeParts
            HeroTimeView(
                hour: parts.hour,
                minute: parts.minute,
                period: parts.period,
                accessibilityTime: viewModel.wakeUpTimeText,
                accessibilityName: "Wake-up time",
                accessibilityHintText: "Double-tap to pick it. Swipe up or down to change it by 5 minutes",
                onHourSwipe: { shift(by: $0 * 60) },
                onMinuteSwipe: { shift(by: $0 * 5) },
                onPeriodSwipe: { shift(by: $0 * 12 * 60) },
                onTap: { isPickingWakeUpTime = true }
            )

            Text("Go to bed at \(Text(viewModel.bedTimeText).foregroundStyle(.dozeTextPrimary).fontWeight(.semibold))")
                .font(.title3)
                .monospacedDigit()
                .multilineTextAlignment(.center)
                .foregroundStyle(.dozeTextSecondary)
                .padding(.top, DozeSpacing.s)

            Text("\(viewModel.sleepDurationText) of sleep")
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(.dozeTextTertiary)
                .padding(.top, DozeSpacing.xs)

            if viewModel.bedTimeHasPassed {
                PassedHint(cyclesThatFit: viewModel.cyclesThatStillFit) { cycles in
                    withAnimation(reduceMotion ? .dozeReduced : .dozeSmooth) { viewModel.select(cycles: cycles) }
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
                theme: .night,
                accessibilityHint: "go to bed at \(viewModel.bedTimeText)"
            )
            .frame(maxWidth: 300)

            // Confirms the alarm and reminder for a few seconds, pushing the screen up.
            if alarm.toast != nil {
                AlarmToast(model: alarm, theme: .night)
                    .padding(.top, DozeSpacing.m)
                    .transition(.alarmToast)
            }
        }
        .animation(reduceMotion ? .dozeReduced : .dozeSmooth, value: viewModel.bedTimeHasPassed)
        .animation(reduceMotion ? .dozeReduced : .dozeSmooth, value: alarm.toast)
        .padding(.horizontal, DozeSpacing.screenMargin)
        .padding(.bottom, DozeSpacing.xl)
    }

    private func shift(by minutes: Int) {
        viewModel.shiftWakeUpTime(byMinutes: minutes)
        swipeSteps += 1
    }
}

// MARK: - Subviews

/// The moon medallion setting behind the horizon: wide, and cut cleanly by the horizon
/// line so its gold ring meets it (a fade made the ring vanish before the line).
/// Its frame is the medallion's width and the part of it above the horizon.
private struct MoonIllustration: View {
    /// The medallion's diameter as a fraction of the content width.
    private static let widthFraction: CGFloat = 0.8
    /// How much of the medallion shows above the horizon.
    private static let visibleFraction: CGFloat = 0.78
    /// The medallion's outer ring (radius 392 + half its 3 pt stroke, in a 1024 canvas)
    /// spans this fraction of the source image's width. Measured from the SVG: a smaller
    /// value lets the ring overflow the frame and get shaved off at the top and sides.
    private static let medallionInImage: CGFloat = 787.0 / 1024

    static func visibleHeight(for diameter: CGFloat) -> CGFloat { diameter * visibleFraction }

    var body: some View {
        Color.clear
            .aspectRatio(1 / Self.visibleFraction, contentMode: .fit)
            .overlay(alignment: .top) {
                GeometryReader { proxy in
                    let side = proxy.size.width / Self.medallionInImage
                    Image("doze_moon_transparent")
                        .resizable()
                        .scaledToFit()
                        .frame(width: side, height: side)
                        .position(x: proxy.size.width / 2, y: proxy.size.width / 2)
                }
            }
            // Cut only at the horizon; the ring's antialiased edge stays whole elsewhere.
            .mask(alignment: .top) {
                Rectangle()
                    .padding(.horizontal, -DozeSpacing.xs)
                    .padding(.top, -DozeSpacing.xs)
            }
            .containerRelativeFrame(.horizontal) { width, _ in
                (width - 2 * DozeSpacing.screenMargin) * Self.widthFraction
            }
            // The oversized image still takes touches above the mask, over the bell.
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Shown when going to bed now is too late for the selected cycles. Offers the most
/// cycles that still fit, in the place where Wake-up shows "Reset".
private struct PassedHint: View {
    let cyclesThatFit: Int?
    let select: (Int) -> Void

    var body: some View {
        if let cycles = cyclesThatFit {
            Button { select(cycles) } label: {
                HStack(spacing: DozeSpacing.xs) {
                    Text("Already past ·")
                        .foregroundStyle(.dozeTextTertiary)
                    Text(cycles == 1 ? "1 cycle still fits" : "\(cycles) cycles still fit")
                        .fontWeight(.semibold)
                        .foregroundStyle(.dozeMoonGold)
                }
                .font(.footnote)
                .monospacedDigit()
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Bedtime already passed")
            .accessibilityHint("Selects the most cycles that still fit")
        } else {
            Text("Already past · Too late for a full cycle")
                .font(.footnote)
                .foregroundStyle(.dozeTextTertiary)
                .frame(minHeight: 44)
        }
    }
}

#Preview {
    BedTimeView()
        .preferredColorScheme(.dark)
}

#Preview("Accessibility 3") {
    BedTimeView()
        .environment(\.dynamicTypeSize, .accessibility3)
        .preferredColorScheme(.dark)
}
