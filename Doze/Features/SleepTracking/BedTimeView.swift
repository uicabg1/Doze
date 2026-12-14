//
//  BedTimeView.swift
//  Doze
//
//  Created by Gadiel Uicab on 08/11/26.
//

import SwiftUI

/// "If I want to wake up at X, when should I go to bed?" The night twin of Wake-up:
/// the hero is the bedtime; sliding the cycle arc changes it. Swiping the time's hour,
/// minutes or AM/PM (hidden shortcut) moves the wake-up time, and tapping it opens a wheel.
struct BedTimeView: View {
    @State private var viewModel = BedTimeViewModel()
    /// Bumped on every swipe step so the haptic fires only for user input, not clock refreshes.
    @State private var swipeSteps = 0
    @State private var isPickingWakeUpTime = false
    /// The moon's full circle, in global coordinates, so the sky's stars keep clear of it.
    @State private var moonFrame: CGRect?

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
                SkyBackground(kind: .night)
                NightAmbience(moon: moonFrame, horizonY: moonFrame.map { $0.minY + MoonIllustration.visibleHeight(for: $0.width) })
            }
        }
        .sensoryFeedback(.selection, trigger: swipeSteps)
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
    }

    private var content: some View {
        VStack(spacing: 0) {
            Text("Bedtime")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.dozeTextPrimary)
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

            Spacer(minLength: 0)

            let parts = viewModel.bedTimeParts
            HeroTimeView(
                hour: parts.hour,
                minute: parts.minute,
                period: parts.period,
                accessibilityTime: viewModel.bedTimeText,
                accessibilityName: "Bedtime",
                accessibilityHintText: "Double-tap to pick a wake-up time. Swipe up or down to change it by 5 minutes",
                onHourSwipe: { shift(by: $0 * 60) },
                onMinuteSwipe: { shift(by: $0 * 5) },
                onPeriodSwipe: { shift(by: $0 * 12 * 60) },
                onTap: { isPickingWakeUpTime = true }
            )
            .padding(.top, DozeSpacing.xs)

            Text("Wake up at \(viewModel.wakeUpTimeText) · \(viewModel.sleepDurationText)")
                .font(.body)
                .monospacedDigit()
                .multilineTextAlignment(.center)
                .foregroundStyle(.dozeTextSecondary)
                .padding(.top, DozeSpacing.s)

            if viewModel.bedTimeHasPassed {
                PassedHint(cyclesThatFit: viewModel.cyclesThatStillFit) { cycles in
                    withAnimation(reduceMotion ? .dozeReduced : .dozeSmooth) { viewModel.select(cycles: cycles) }
                }
                .transition(.opacity)
            }

            Spacer(minLength: DozeSpacing.xl)

            CycleArcView(
                cycles: Binding(get: { viewModel.selectedCycles }, set: { viewModel.select(cycles: $0) }),
                range: (viewModel.availableCycles.first ?? 0)...(viewModel.availableCycles.last ?? 7),
                theme: .night,
                accessibilityHint: "go to bed at \(viewModel.bedTimeText)"
            )
            .frame(maxWidth: 300)
        }
        .animation(reduceMotion ? .dozeReduced : .dozeSmooth, value: viewModel.bedTimeHasPassed)
        .padding(.horizontal, DozeSpacing.screenMargin)
        .padding(.bottom, DozeSpacing.xl)
    }

    private func shift(by minutes: Int) {
        viewModel.shiftWakeUpTime(byMinutes: minutes)
        swipeSteps += 1
    }
}

// MARK: - Subviews

/// The moon medallion setting behind the horizon, like the sun behind its clouds on
/// Wake-up: wide, cut by the horizon and fading into it. Its frame is the medallion's
/// width and the part of it above the horizon.
private struct MoonIllustration: View {
    /// The medallion's diameter as a fraction of the content width.
    private static let widthFraction: CGFloat = 0.8
    /// How much of the medallion shows above the horizon.
    private static let visibleFraction: CGFloat = 0.78
    /// The medallion fills this fraction of the source image's width.
    private static let medallionInImage: CGFloat = 0.7625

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
            .clipped()
            .mask {
                LinearGradient(
                    stops: [.init(color: .black, location: 0.75), .init(color: .clear, location: 1)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .containerRelativeFrame(.horizontal) { width, _ in
                (width - 2 * DozeSpacing.screenMargin) * Self.widthFraction
            }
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
