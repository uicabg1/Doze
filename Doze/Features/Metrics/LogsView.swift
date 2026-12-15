//
//  LogsView.swift
//  Doze
//
//  Created by Gadiel Uicab on 08/11/26.
//

import SwiftUI
import SwiftData
import Combine

/// "How have I been sleeping?" The hero is the average of the last 7 nights; touching a bar
/// turns it into that night, and touching it again opens it to fix anything that doesn't add up.
/// Below, the week's nights and a link to the whole history.
struct LogsView: View {
    /// Switches to the Energy tab, from the empty state.
    var onRateEnergy: () -> Void = {}

    @State private var viewModel = LogsViewModel()
    @State private var editing: LogsViewModel.Night?
    @State private var deleting: SleepRecord?
    @State private var showsAllNights = false

    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    Text("Logs")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.dozeTextPrimary)
                        .padding(.top, DozeSpacing.s)

                    if viewModel.hasNights {
                        content
                    } else {
                        EmptyLogs(onRateEnergy: onRateEnergy)
                            .padding(.top, DozeSpacing.xxxl * 2)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, DozeSpacing.screenMargin)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(Color.dozeCanvas.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showsAllNights) {
                AllNightsView(
                    viewModel: viewModel,
                    onEdit: { editing = $0 },
                    onDelete: { deleting = $0 }
                )
            }
        }
        .tint(.dozeAccent)
        .animation(reduceMotion ? .dozeReduced : .dozeSnappy, value: viewModel.selectedDay)
        .sensoryFeedback(.selection, trigger: viewModel.selectedDay)
        .sheet(item: $editing) { night in
            EditNightSheet(record: night.record, day: night.day)
        }
        .confirmationDialog(
            "Delete this night?",
            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
            titleVisibility: .visible,
            presenting: deleting
        ) { record in
            Button("Delete night", role: .destructive) { delete(record) }
        } message: { _ in
            Text("Its times, energy and note will be gone.")
        }
        .task {
            reload()
            #if DEBUG
            // `-logsSelectedDay <n>` selects the night n days ago, for screenshots.
            if UserDefaults.standard.object(forKey: "logsSelectedDay") != nil, let today = viewModel.today,
               let day = Calendar.current.date(byAdding: .day, value: -UserDefaults.standard.integer(forKey: "logsSelectedDay"), to: today) {
                viewModel.select(day)
            }
            // `-logsEditDay <n>` opens the sheet for the night n days ago; `-logsAllNights YES` opens the history.
            if UserDefaults.standard.object(forKey: "logsEditDay") != nil, let today = viewModel.today,
               let day = Calendar.current.date(byAdding: .day, value: -UserDefaults.standard.integer(forKey: "logsEditDay"), to: today) {
                editing = viewModel.week.first { $0.day == day }
            }
            showsAllNights = UserDefaults.standard.bool(forKey: "logsAllNights")
            #endif
        }
        // Any save (Energy, the edit sheet, a delete) refreshes the week.
        .onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave).receive(on: RunLoop.main)) { _ in
            reload()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { reload() }
        }
    }

    @ViewBuilder
    private var content: some View {
        WeeklySummary(
            label: viewModel.heroLabel,
            minutes: viewModel.heroMinutes,
            placeholder: viewModel.isSelectedNightMissing ? "Not logged" : "No nights this week",
            subtitle: subtitle,
            energy: energy,
            onAdd: { editing = viewModel.selectedNight }
        )
        .padding(.top, DozeSpacing.xl)

        VStack(alignment: .leading, spacing: DozeSpacing.m) {
            HStack(alignment: .firstTextBaseline) {
                Text("This week")
                    .font(.headline)
                    .foregroundStyle(.dozeTextPrimary)
                Spacer()
                WeekAverageButton(isVisible: viewModel.selectedDay != nil) { viewModel.showWeek() }
            }

            WeekSleepChart(
                days: viewModel.week.map { .init(day: $0.day, hours: $0.record.map { Double(viewModel.minutesAsleep($0)) / 60 }) },
                highlighted: viewModel.selectedDay ?? viewModel.today,
                selected: viewModel.selectedDay,
                planHours: viewModel.planHours,
                planCycles: viewModel.planCycles,
                accessibilityValue: chartAccessibilityValue,
                onSelect: { viewModel.select($0) },
                onOpen: { day in editing = viewModel.week.first { $0.day == day } }
            )
        }
        .padding(.top, DozeSpacing.xxl)

        NightList(
            viewModel: viewModel,
            onEdit: { editing = $0 },
            onDelete: { deleting = $0 },
            onShowAll: { showsAllNights = true }
        )
        .padding(.top, DozeSpacing.xxl)
        .padding(.bottom, DozeSpacing.xxl)
    }

    private var subtitle: WeeklySummary.Subtitle {
        if let night = viewModel.selectedNight {
            guard let record = night.record else { return .add }
            return .night(
                bedTime: viewModel.timeText(record.bedTime),
                wakeTime: viewModel.timeText(record.wakeTime),
                cycles: viewModel.cycles(of: record)
            )
        }
        return .text(viewModel.weekSubtitle)
    }

    private var energy: WeeklySummary.Energy? {
        if let night = viewModel.selectedNight {
            guard let record = night.record, let level = EnergyLevel(rawValue: record.energyLevel) else { return nil }
            return .init(level: level, text: "Energy \(level.rawValue)")
        }
        guard let level = viewModel.averageEnergyLevel else { return nil }
        return .init(level: level, text: "\(viewModel.averageEnergyText) avg energy")
    }

    private var chartAccessibilityValue: String {
        guard let night = viewModel.selectedNight else {
            return viewModel.averageMinutes.map { "Average \(ClockFormatter.duration(minutes: $0)) a night" } ?? "No nights this week"
        }
        let day = viewModel.dayText(night.day)
        guard let record = night.record else { return "\(day), not logged" }
        return "\(day), \(viewModel.durationText(of: record)), \(viewModel.cycles(of: record)) cycles"
    }

    private func reload() {
        viewModel.load(store: SleepLogStore(context: modelContext))
    }

    private func delete(_ record: SleepRecord) {
        try? SleepLogStore(context: modelContext).delete(record)
        deleting = nil
    }
}

// MARK: - Summary: the hero becomes the night you touch

struct WeeklySummary: View {
    enum Subtitle: Hashable {
        case text(String)
        case night(bedTime: String, wakeTime: String, cycles: Int)
        /// A selected day with no record.
        case add
    }

    struct Energy: Equatable {
        let level: EnergyLevel
        let text: String
    }

    let label: String
    /// `nil` shows `placeholder` in the numbers' place, keeping their height.
    let minutes: Int?
    let placeholder: String
    let subtitle: Subtitle
    let energy: Energy?
    let onAdd: () -> Void

    @ScaledMetric(relativeTo: .largeTitle) private var numberSize: CGFloat = 64

    var body: some View {
        VStack(spacing: DozeSpacing.s) {
            VStack(spacing: DozeSpacing.s) {
                HeroLabel(LocalizedStringKey(label))
                    .id(label)
                    .transition(.blurReplace)

                ZStack {
                    numbers.opacity(minutes == nil ? 0 : 1)
                    Text(placeholder)
                        .font(.title.weight(.medium))
                        .foregroundStyle(.dozeTextTertiary)
                        .opacity(minutes == nil ? 1 : 0)
                }
            }
            // VoiceOver: "Sat 12, 8 h 10 min" or "Last 7 nights, 7 h 20 min".
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label.capitalized)
            .accessibilityValue(minutes.map { ClockFormatter.duration(minutes: $0) } ?? placeholder)

            subtitleView
                .font(.footnote)
                .id(subtitle)
                .transition(.blurReplace)

            energyLine
                .opacity(energy == nil ? 0 : 1)
                .accessibilityHidden(energy == nil)
                .padding(.top, DozeSpacing.s)
        }
    }

    private var numbers: some View {
        let shown = minutes ?? 0
        return HStack(alignment: .firstTextBaseline, spacing: DozeSpacing.xs) {
            Text("\(shown / 60)")
                .font(.system(size: numberSize, weight: .semibold))
                .contentTransition(.numericText(value: Double(shown / 60)))
            Text("h")
                .font(.title2.weight(.medium))
                .foregroundStyle(.dozeTextSecondary)
            Text(String(format: "%02d", shown % 60))
                .font(.system(size: numberSize, weight: .semibold))
                .contentTransition(.numericText(value: Double(shown % 60)))
                .padding(.leading, DozeSpacing.s)
            Text("min")
                .font(.title2.weight(.medium))
                .foregroundStyle(.dozeTextSecondary)
        }
        .monospacedDigit()
        .foregroundStyle(.dozeTextPrimary)
    }

    @ViewBuilder
    private var subtitleView: some View {
        switch subtitle {
        case .text(let text):
            Text(text)
                .multilineTextAlignment(.center)
                .foregroundStyle(.dozeTextSecondary)
        case .night(let bedTime, let wakeTime, let cycles):
            // One line when it fits; with large text, the times and the cycles on separate lines.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: DozeSpacing.xs) {
                    times(bedTime, wakeTime)
                    Text("· \(cycles) cycles").fixedSize()
                }
                VStack(spacing: 0) {
                    times(bedTime, wakeTime)
                    Text("\(cycles) cycles")
                }
            }
            .monospacedDigit()
            .foregroundStyle(.dozeTextSecondary)
        case .add:
            // The 44 pt touch area spills over its neighbours instead of pushing the chart down.
            Button(action: onAdd) {
                Text("Add this night")
                    .fontWeight(.semibold)
                    .foregroundStyle(.dozeAccent)
                    .contentShape(Rectangle().inset(by: -DozeSpacing.m))
            }
            .buttonStyle(.plain)
        }
    }

    private func times(_ bedTime: String, _ wakeTime: String) -> some View {
        HStack(spacing: DozeSpacing.xs) {
            Text(bedTime).fixedSize()
            Image(systemName: "arrow.right")
                .imageScale(.small)
                .foregroundStyle(.dozeTextTertiary)
                .accessibilityLabel("to")
            Text(wakeTime).fixedSize()
        }
    }

    private var energyLine: some View {
        HStack(spacing: DozeSpacing.s) {
            RowBattery(level: energy?.level)
            Text(energy?.text ?? " ")
                .monospacedDigit()
                .foregroundStyle(.dozeTextPrimary)
                .contentTransition(.numericText())
            Text("· \(energy?.level.title ?? "")")
                .foregroundStyle(.dozeTextSecondary)
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }
}

/// "Week average" in the chart's header: back from a selected night to the week.
/// It fades in and out without moving anything around it.
private struct WeekAverageButton: View {
    let isVisible: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("Week average")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.dozeAccent)
                .contentShape(Rectangle().inset(by: -DozeSpacing.m))
        }
        .buttonStyle(.plain)
        .opacity(isVisible ? 1 : 0)
        .offset(y: isVisible ? 0 : DozeSpacing.s)
        .allowsHitTesting(isVisible)
        .accessibilityHidden(!isVisible)
    }
}

// MARK: - Nights

private struct NightList: View {
    let viewModel: LogsViewModel
    let onEdit: (LogsViewModel.Night) -> Void
    let onDelete: (SleepRecord) -> Void
    let onShowAll: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DozeSpacing.m) {
            Text("Nights")
                .font(.headline)
                .foregroundStyle(.dozeTextPrimary)

            VStack(spacing: 0) {
                ForEach(Array(viewModel.week.reversed().enumerated()), id: \.element.id) { index, night in
                    if index > 0 {
                        Rectangle().fill(.dozeStroke).frame(height: 0.5)
                            .padding(.leading, DozeSpacing.l)
                    }
                    Button { onEdit(night) } label: {
                        NightRow(dayText: viewModel.dayText(night.day), content: viewModel.rowContent(for: night))
                            .background(night.day == viewModel.selectedDay ? Color.dozeSurfaceHigh : .clear)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        if let record = night.record {
                            Button("Edit night", systemImage: "pencil") { onEdit(night) }
                            Button("Delete night", systemImage: "trash", role: .destructive) { onDelete(record) }
                        } else {
                            Button("Add night", systemImage: "plus") { onEdit(night) }
                        }
                    }
                }

                Rectangle().fill(.dozeStroke).frame(height: 0.5)
                Button(action: onShowAll) {
                    HStack {
                        Text("All nights")
                            .foregroundStyle(.dozeTextPrimary)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.dozeTextTertiary)
                    }
                    .font(.subheadline)
                    .padding(.horizontal, DozeSpacing.l)
                    .frame(minHeight: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .background(.dozeSurface)
            .clipShape(RoundedRectangle(cornerRadius: DozeRadius.m, style: .continuous))
        }
    }
}

extension LogsViewModel {
    /// What a row shows for a night, or `nil` if it was not logged.
    func rowContent(for night: Night) -> NightRow.Content? {
        guard let record = night.record else { return nil }
        return NightRow.Content(
            bedTime: timeText(record.bedTime),
            wakeTime: timeText(record.wakeTime),
            duration: durationText(of: record),
            energy: EnergyLevel(rawValue: record.energyLevel)
        )
    }
}

// MARK: - Empty

private struct EmptyLogs: View {
    let onRateEnergy: () -> Void

    var body: some View {
        VStack(spacing: DozeSpacing.l) {
            Image("doze_moon_transparent")
                .resizable()
                .scaledToFit()
                .frame(width: 120)
                .accessibilityHidden(true)

            VStack(spacing: DozeSpacing.s) {
                Text("No nights yet")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.dozeTextPrimary)
                Text("Rate your energy tomorrow morning\nand your night shows up here.")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.dozeTextSecondary)
            }

            Button("Go to Energy", action: onRateEnergy)
                .font(.headline)
                .foregroundStyle(.dozeAccent)
                .frame(minHeight: 44)
        }
    }
}

#if DEBUG
#Preview("With nights") {
    let container = try! ModelContainer(for: SleepRecord.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    SampleNights.full.insert(into: container.mainContext)
    return LogsView()
        .modelContainer(container)
        .preferredColorScheme(.dark)
}
#endif

#Preview("Empty") {
    LogsView()
        .modelContainer(for: SleepRecord.self, inMemory: true)
        .preferredColorScheme(.dark)
}
