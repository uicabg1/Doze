//
//  EditNightSheet.swift
//  Doze
//

import SwiftUI
import SwiftData

/// "Edit night" (or "Add night"): fix one night's times, the minutes it took to fall asleep,
/// the energy and the note, or delete it. Opened from a row, or by tapping a selected bar again.
struct EditNightSheet: View {
    @State private var viewModel: EditNightViewModel
    @State private var editingTime: EditedTime?
    @State private var confirmsDelete = false
    @State private var saveFailed = false
    @FocusState private var isNoteFocused: Bool

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    private enum EditedTime: String, Identifiable {
        case bedTime, wakeTime
        var id: String { rawValue }
    }

    init(record: SleepRecord?, day: Date) {
        _viewModel = State(initialValue: EditNightViewModel(record: record, day: day))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DozeSpacing.xl) {
                header

                VStack(alignment: .leading, spacing: DozeSpacing.xs) {
                    Text(viewModel.title)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.dozeTextPrimary)
                    Text(viewModel.dayText)
                        .font(.footnote)
                        .foregroundStyle(.dozeTextSecondary)
                }

                VStack(alignment: .leading, spacing: DozeSpacing.s) {
                    timesCard
                    Group {
                        if let problem = viewModel.problemText {
                            Text(problem).foregroundStyle(.dozeError)
                        } else {
                            Text("Asleep \(viewModel.durationText)")
                                .monospacedDigit()
                                .foregroundStyle(.dozeTextSecondary)
                        }
                    }
                    .font(.footnote)
                    .contentTransition(.numericText())
                    .animation(.dozeSnappy, value: viewModel.durationText)
                }

                VStack(alignment: .leading, spacing: DozeSpacing.m) {
                    Text("Energy")
                        .font(.headline)
                        .foregroundStyle(.dozeTextPrimary)
                    EnergyPicker(level: $viewModel.energy)
                }

                VStack(alignment: .leading, spacing: DozeSpacing.m) {
                    Text("Note")
                        .font(.headline)
                        .foregroundStyle(.dozeTextPrimary)
                    TextField("Dreams, wake-ups, that second coffee…", text: $viewModel.note, axis: .vertical)
                        .lineLimit(3...6)
                        .focused($isNoteFocused)
                        .foregroundStyle(.dozeTextPrimary)
                        .tint(.dozeAccent)
                        .padding(DozeSpacing.m)
                        .background(.dozeSurface, in: RoundedRectangle(cornerRadius: DozeRadius.m, style: .continuous))
                }

                if !viewModel.isNew {
                    Button("Delete night", role: .destructive) { confirmsDelete = true }
                        .foregroundStyle(.dozeError)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
            }
            .padding(.horizontal, DozeSpacing.screenMargin)
            .padding(.top, DozeSpacing.l)
            .padding(.bottom, DozeSpacing.xxl)
        }
        .scrollDismissesKeyboard(.interactively)
        .presentationDetents([.large])
        .presentationBackground(.dozeBackground)
        .presentationCornerRadius(DozeRadius.l)
        .sensoryFeedback(.selection, trigger: viewModel.energy)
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
        .confirmationDialog("Delete this night?", isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button("Delete night", role: .destructive, action: delete)
        } message: {
            Text("Its times, energy and note will be gone.")
        }
        .alert("Couldn't save", isPresented: $saveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your changes are still here. Try again in a moment.")
        }
    }

    private var header: some View {
        HStack {
            Button("Cancel") { dismiss() }
                .foregroundStyle(.dozeTextSecondary)
            Spacer()
            Button("Done", action: save)
                .fontWeight(.semibold)
                .foregroundStyle(viewModel.canSave ? .dozeAccent : .dozeTextTertiary)
                .disabled(!viewModel.canSave)
        }
        .frame(minHeight: 44)
    }

    private var timesCard: some View {
        VStack(spacing: 0) {
            TimeRow(label: "Went to bed", value: viewModel.bedTimeText) { editingTime = .bedTime }
            RowSeparator()
            TimeRow(label: "Woke up", value: viewModel.wakeTimeText) { editingTime = .wakeTime }
            RowSeparator()
            HStack(spacing: DozeSpacing.m) {
                Text("Fell asleep in")
                    .foregroundStyle(.dozeTextSecondary)
                Spacer()
                Text(viewModel.latencyText)
                    .monospacedDigit()
                    .fontWeight(.medium)
                    .foregroundStyle(.dozeTextPrimary)
                    .contentTransition(.numericText(value: Double(viewModel.latencyMinutes)))
                    .animation(.dozeSnappy, value: viewModel.latencyMinutes)
                Stepper(
                    "Fell asleep in",
                    value: Binding(get: { viewModel.latencyMinutes }, set: { viewModel.setLatency($0) }),
                    in: EditNightViewModel.latencyRange,
                    step: EditNightViewModel.latencyStep
                )
                .labelsHidden()
                .accessibilityValue(viewModel.latencyText)
            }
            .padding(.horizontal, DozeSpacing.l)
            .frame(minHeight: 52)
        }
        .font(.body)
        .background(.dozeSurface, in: RoundedRectangle(cornerRadius: DozeRadius.m, style: .continuous))
    }

    private func save() {
        isNoteFocused = false
        do {
            try viewModel.save(store: SleepLogStore(context: modelContext))
            dismiss()
        } catch {
            saveFailed = true
        }
    }

    private func delete() {
        do {
            try viewModel.delete(store: SleepLogStore(context: modelContext))
            dismiss()
        } catch {
            saveFailed = true
        }
    }
}

// MARK: - Pieces

/// "Went to bed  11:15 p.m." — tapping it opens a time wheel.
private struct TimeRow: View {
    let label: String
    let value: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(label).foregroundStyle(.dozeTextSecondary)
                Spacer()
                Text(value)
                    .monospacedDigit()
                    .fontWeight(.medium)
                    .foregroundStyle(.dozeTextPrimary)
            }
            .padding(.horizontal, DozeSpacing.l)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(value)
        .accessibilityHint("Opens a time wheel")
    }
}

private struct RowSeparator: View {
    var body: some View {
        Rectangle()
            .fill(.dozeStroke)
            .frame(height: 0.5)
            .padding(.leading, DozeSpacing.l)
    }
}

/// A compact version of Energy's battery: tap a cell or slide across to rate, with the word beside it.
private struct EnergyPicker: View {
    @Binding var level: EnergyLevel?

    private let size = CGSize(width: 150, height: 56)

    var body: some View {
        HStack(spacing: DozeSpacing.l) {
            EnergyBattery(
                filled: level?.rawValue ?? 0,
                outline: level == nil ? .dozeStroke : .dozeGoldMuted,
                inset: DozeSpacing.s,
                gap: DozeSpacing.xs
            )
            .frame(width: size.width, height: size.height)
            .animation(.dozeSnappy, value: level)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { value in
                    let cellsWidth = size.width - EnergyBattery.capLength()
                    let index = Int((value.location.x / cellsWidth) * CGFloat(EnergyLevel.allCases.count))
                    level = EnergyLevel(rawValue: min(max(index, 0), 4) + 1)
                }
            )

            Text(level?.title ?? "Tap to rate")
                .font(.title3.weight(level == nil ? .regular : .semibold))
                .foregroundStyle(level == nil ? .dozeTextTertiary : .dozeTextPrimary)
                .contentTransition(.opacity)
                .animation(.dozeSnappy, value: level)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Energy")
        .accessibilityValue(level?.accessibilityValue ?? "Not rated")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: level = level?.next ?? .drained
            case .decrement: level = level?.previous ?? .drained
            @unknown default: break
            }
        }
    }
}
