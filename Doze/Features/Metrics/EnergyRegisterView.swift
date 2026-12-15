//
//  EnergyRegisterView.swift
//  Doze
//
//  Created by Gadiel Uicab on 08/11/26.
//

import SwiftUI
import SwiftData

/// "How do you feel after last night?" Rate this morning's energy in one touch, add a note
/// if you want, and save it as today's night. The hero is the energy selector.
struct EnergyRegisterView: View {
    @State private var viewModel = EnergyLogViewModel()
    @State private var editingTime: EditedTime?
    @State private var saveFailed = false
    @FocusState private var isNoteFocused: Bool

    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase

    private enum EditedTime: String, Identifiable {
        case bedTime, wakeTime
        var id: String { rawValue }
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                content
                    .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Color.dozeCanvas.ignoresSafeArea())
        .onTapGesture { isNoteFocused = false }
        .sensoryFeedback(.selection, trigger: viewModel.selectedLevel)
        .sensoryFeedback(.success, trigger: viewModel.saveCount)
        .sheet(item: $editingTime) { edited in
            switch edited {
            case .bedTime:
                TimeWheelSheet(
                    title: "When did you go to bed?",
                    label: "Bedtime",
                    selection: Binding(get: { viewModel.bedTime }, set: { viewModel.setBedTime($0) })
                )
            case .wakeTime:
                TimeWheelSheet(
                    title: "When did you wake up?",
                    label: "Wake-up time",
                    selection: Binding(get: { viewModel.wakeTime }, set: { viewModel.setWakeTime($0) })
                )
            }
        }
        .alert("Couldn't save", isPresented: $saveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your rating is still here. Try again in a moment.")
        }
        .task { load() }
        // The alarm's "I'm up" just logged this morning's night: show it, ready to rate.
        .onChange(of: AlarmState.shared.confirmationCount) { load() }
        .onChange(of: scenePhase) { _, phase in
            // A new morning starts fresh; the same day keeps what is on screen.
            if phase == .active, !Calendar.current.isDateInToday(viewModel.wakeTime) { load() }
        }
    }

    private var content: some View {
        VStack(spacing: 0) {
            Text("Energy")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.dozeTextPrimary)
                .padding(.top, DozeSpacing.s)

            LastNightLine(
                bedTime: viewModel.bedTimeText,
                wakeTime: viewModel.wakeTimeText,
                duration: viewModel.sleepDurationText,
                isSuggested: viewModel.isSuggested,
                onEditBedTime: { editingTime = .bedTime },
                onEditWakeTime: { editingTime = .wakeTime }
            )
            .padding(.top, DozeSpacing.xs)

            Spacer(minLength: DozeSpacing.xxl)

            VStack(spacing: DozeSpacing.l) {
                HeroLabel("RATE YOUR ENERGY")
                selector
                LevelName(level: viewModel.selectedLevel)
            }

            Spacer(minLength: DozeSpacing.xxl)

            NoteField(text: $viewModel.note, isFocused: $isNoteFocused)

            Button(action: save) {
                HStack(spacing: DozeSpacing.s) {
                    if viewModel.isSaved {
                        Image(systemName: "checkmark")
                            .symbolEffect(.bounce, value: viewModel.saveCount)
                            .transition(.opacity)
                    }
                    Text(viewModel.buttonTitle)
                        .contentTransition(.opacity)
                }
            }
            .buttonStyle(.dozePrimary)
            .disabled(!viewModel.canSave)
            .animation(.dozeSnappy, value: viewModel.buttonTitle)
            .padding(.top, DozeSpacing.l)
            .padding(.bottom, DozeSpacing.l)
        }
        .padding(.horizontal, DozeSpacing.screenMargin)
    }

    private var selector: some View {
        EnergySelector(level: Binding(get: { viewModel.selectedLevel }, set: { viewModel.selectedLevel = $0 }))
    }

    private func load() {
        viewModel.load(store: SleepLogStore(context: modelContext))
        #if DEBUG
        // `-energyPreviewLevel <1…5>` picks a level for screenshots.
        if let preview = EnergyLevel(rawValue: UserDefaults.standard.integer(forKey: "energyPreviewLevel")) {
            viewModel.select(preview)
        }
        #endif
    }

    private func save() {
        isNoteFocused = false
        do {
            try viewModel.save()
        } catch {
            saveFailed = true
        }
    }
}

// MARK: - Last night

/// "Last night 11:15 PM → 7:00 AM · 7 h 30 min"; each time opens a wheel. While the night
/// is only the app's guess it reads "Suggested", with the times in grey until touched.
private struct LastNightLine: View {
    let bedTime: String
    let wakeTime: String
    let duration: String
    let isSuggested: Bool
    let onEditBedTime: () -> Void
    let onEditWakeTime: () -> Void

    private var title: String { isSuggested ? "Suggested" : "Last night" }

    var body: some View {
        // One line when it fits; at large text sizes, three short lines that never break a time.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: DozeSpacing.xs) {
                Text(title)
                times
                Text("· \(duration)").monospacedDigit()
            }
            VStack(spacing: 0) {
                Text(title)
                times
                Text(duration).monospacedDigit()
            }
        }
        .font(.footnote)
        .foregroundStyle(.dozeTextSecondary)
    }

    private var times: some View {
        HStack(spacing: DozeSpacing.xs) {
            timeButton(bedTime, label: "Bedtime", action: onEditBedTime)
            Image(systemName: "arrow.right")
                .imageScale(.small)
                .foregroundStyle(.dozeTextTertiary)
                .accessibilityHidden(true)
            timeButton(wakeTime, label: "Woke up", action: onEditWakeTime)
        }
    }

    private func timeButton(_ time: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(time)
                .fontWeight(.medium)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(isSuggested ? .dozeTextSecondary : .dozeTextPrimary)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isSuggested ? "\(label), suggested" : label)
        .accessibilityValue(time)
        .accessibilityHint("Opens a time wheel")
    }
}

// MARK: - Selector

/// The hero: one battery with five cells. Tap a cell or slide across to fill it.
private struct EnergySelector: View {
    @Binding var level: EnergyLevel?

    var body: some View {
        VStack(spacing: DozeSpacing.s) {
            GeometryReader { proxy in
                EnergyBattery(
                    filled: level?.rawValue ?? 0,
                    outline: level == nil ? .dozeStroke : .dozeGoldMuted,
                    gap: DozeSpacing.s
                )
                .animation(.dozeSnappy, value: level)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            level = Self.level(at: value.location.x, width: proxy.size.width)
                        }
                )
            }
            .frame(height: 96)

            // Numbers under each cell (same inset and gaps as the cells), so the scale reads at a glance.
            HStack(spacing: 0) {
                HStack(spacing: DozeSpacing.s) {
                    ForEach(EnergyLevel.allCases, id: \.self) { item in
                        Text("\(item.rawValue)")
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(item == level ? .dozeAccent : .dozeTextTertiary)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, DozeSpacing.s)
                // Room for the cap.
                Color.clear.frame(width: EnergyBattery.capLength(), height: 0)
            }
            .accessibilityHidden(true)
        }
        .frame(width: 232)
        .modifier(EnergyAccessibility(level: $level))
    }

    /// Which level a touch at `x` picks, across the cell area (left padding to the cap).
    static func level(at x: CGFloat, width: CGFloat) -> EnergyLevel {
        let cellsWidth = max(1, width - EnergyBattery.capLength())
        let index = Int((x / cellsWidth) * CGFloat(EnergyLevel.allCases.count))
        return EnergyLevel(rawValue: min(max(index, 0), 4) + 1) ?? .okay
    }
}

/// The selector reads as one adjustable element: "Energy, 4 of 5, Rested".
private struct EnergyAccessibility: ViewModifier {
    @Binding var level: EnergyLevel?

    func body(content: Content) -> some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Energy")
            .accessibilityValue(level?.accessibilityValue ?? "Not rated")
            .accessibilityHint("Swipe up or down to rate")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: level = level?.next ?? .drained
                case .decrement: level = level?.previous ?? .drained
                @unknown default: break
                }
            }
    }
}

/// The level's word under the selector, or a quiet prompt before rating.
private struct LevelName: View {
    let level: EnergyLevel?

    var body: some View {
        Text(level?.title ?? "Tap to rate")
            .font(.title3.weight(level == nil ? .regular : .semibold))
            .foregroundStyle(level == nil ? .dozeTextTertiary : .dozeTextPrimary)
            .contentTransition(.opacity)
            .transition(.blurReplace)
            .id(level)
            .animation(.dozeSnappy, value: level)
            .accessibilityHidden(true)
    }
}

// MARK: - Note

private struct NoteField: View {
    @Binding var text: String
    var isFocused: FocusState<Bool>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: DozeSpacing.m) {
            Text("How do you feel upon waking?")
                .font(.headline)
                .foregroundStyle(.dozeTextPrimary)

            ZStack(alignment: .topLeading) {
                if text.isEmpty {
                    Text("Dreams, wake-ups, that second coffee…")
                        .foregroundStyle(.dozeTextTertiary)
                        .padding(.top, DozeSpacing.s)
                        .padding(.leading, DozeSpacing.xs) // lines up with TextEditor's own text inset
                        .accessibilityHidden(true)
                }
                TextEditor(text: $text)
                    .focused(isFocused)
                    .scrollContentBackground(.hidden)
                    .foregroundStyle(.dozeTextPrimary)
                    .tint(.dozeAccent)
                    .accessibilityLabel("Note")
            }
            .font(.body)
            .frame(height: DozeSpacing.xxxl * 2) // about four lines; scrolls inside when longer
            .padding(DozeSpacing.m)
            .background(.dozeSurface, in: RoundedRectangle(cornerRadius: DozeRadius.m, style: .continuous))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    EnergyRegisterView()
        .modelContainer(for: SleepRecord.self, inMemory: true)
        .preferredColorScheme(.dark)
}
