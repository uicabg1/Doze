//
//  SettingsView.swift
//  Doze
//
//  Created by Gadiel Uicab on 08/11/26.
//

import SwiftUI
import SwiftData
import Combine
import UniformTypeIdentifiers

/// "How do I sleep, and where are my nights?" The hero is how long you take to fall asleep
/// (it changes every plan); below, your usual plan, your nights as data you own, and About.
/// Decision 18.
struct SettingsView: View {
    @State private var viewModel = SettingsViewModel()
    @State private var isPickingLatency = false
    @State private var isShowingGuide = false
    @State private var isImporting = false
    @State private var isConfirmingDelete = false
    @State private var notice: Notice?
    @State private var importCount = 0

    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Text("Settings")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.dozeTextPrimary)
                    .padding(.top, DozeSpacing.s)

                LatencyHero(
                    minutes: viewModel.latencyMinutes,
                    onStep: { viewModel.shiftLatency(bySteps: $0) },
                    onSelect: { viewModel.setLatency($0) },
                    onTap: { isPickingLatency = true }
                )
                .padding(.top, DozeSpacing.xl)

                PlanCard(viewModel: viewModel)
                    .padding(.top, DozeSpacing.xxl)

                DataSection(
                    viewModel: viewModel,
                    onImport: { isImporting = true },
                    onDelete: { isConfirmingDelete = true }
                )
                .padding(.top, DozeSpacing.xxl)

                AboutSection(sinceText: viewModel.sinceText, onOpen: { isShowingGuide = true })
                    .padding(.top, DozeSpacing.xxl)
                    .padding(.bottom, DozeSpacing.xxl)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, DozeSpacing.screenMargin)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color.dozeCanvas.ignoresSafeArea())
        .tint(.dozeAccent)
        .animation(reduceMotion ? .dozeReduced : .dozeSnappy, value: viewModel.latencyMinutes)
        .animation(reduceMotion ? .dozeReduced : .dozeSnappy, value: viewModel.planCycles)
        .sensoryFeedback(.selection, trigger: viewModel.latencyMinutes)
        .sensoryFeedback(.selection, trigger: viewModel.planCycles)
        .sensoryFeedback(.success, trigger: importCount)
        .sheet(isPresented: $isPickingLatency) {
            LatencyWheelSheet(
                selection: Binding(get: { viewModel.latencyMinutes }, set: { viewModel.setLatency($0) })
            )
        }
        .sheet(isPresented: $isShowingGuide) {
            CyclesGuideSheet(latencyMinutes: viewModel.latencyMinutes, planText: viewModel.planText)
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.commaSeparatedText, .plainText]) { result in
            importFile(result)
        }
        .confirmationDialog("Delete all nights?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("Delete all nights", role: .destructive, action: deleteAll)
        } message: {
            Text(viewModel.nightCount == 1
                 ? "Your only night will be gone from this iPhone. Export it first if you want a copy."
                 : "All \(viewModel.nightCount) nights will be gone from this iPhone. Export them first if you want a copy.")
        }
        .alert(notice?.title ?? "", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } }), presenting: notice) { _ in
            Button("OK", role: .cancel) {}
        } message: { notice in
            Text(notice.message)
        }
        .task {
            reload()
            #if DEBUG
            // `-settingsShowGuide YES` opens "How cycles work", for screenshots.
            isShowingGuide = UserDefaults.standard.bool(forKey: "settingsShowGuide")
            if let message = UserDefaults.standard.string(forKey: "settingsNotice") {
                notice = Notice(title: "Nights imported", message: message)
            }
            #endif
        }
        // Energy, Logs and imports all save: the count and the hidden detail stay current.
        .onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave).receive(on: RunLoop.main)) { _ in
            reload()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { reload() }
        }
    }

    private func reload() {
        viewModel.load(store: SleepLogStore(context: modelContext))
    }

    private func importFile(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let isScoped = url.startAccessingSecurityScopedResource()
            defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
            let text = try String(contentsOf: url, encoding: .utf8)
            notice = Notice(title: "Nights imported", message: try viewModel.importCSV(text))
            importCount += 1
        } catch SleepRecordCSV.DecodingError.notADozeFile {
            notice = Notice(
                title: "This isn't a Doze file",
                message: "Pick a file you exported from Doze. Its first line starts with wake_time."
            )
        } catch {
            notice = Notice(title: "Couldn't read the file", message: "Nothing was imported. Try saving it to Files and picking it again.")
        }
    }

    private func deleteAll() {
        do {
            try viewModel.deleteAll()
        } catch {
            notice = Notice(title: "Couldn't delete your nights", message: "Nothing was deleted. Try again.")
        }
    }
}

private struct Notice: Equatable {
    let title: String
    let message: String
}

// MARK: - Hero: how long you take to fall asleep

private struct LatencyHero: View {
    let minutes: Int
    let onStep: (Int) -> Void
    /// Picks a value from the scale (touch or slide along it).
    let onSelect: (Int) -> Void
    let onTap: () -> Void

    @ScaledMetric(relativeTo: .largeTitle) private var numberSize: CGFloat = 64

    var body: some View {
        VStack(spacing: DozeSpacing.s) {
            HeroLabel("FALL ASLEEP IN")

            HStack(alignment: .firstTextBaseline, spacing: DozeSpacing.xs) {
                Text("\(minutes)")
                    .font(.system(size: numberSize, weight: .semibold))
                    .foregroundStyle(.dozeTextPrimary)
                    .contentTransition(.numericText(value: Double(minutes)))
                Text("min")
                    .font(.title2.weight(.medium))
                    .foregroundStyle(.dozeTextSecondary)
            }
            .monospacedDigit()
            // Hidden: swipe up or down moves it 5 min a step; tap opens a wheel.
            .swipeSteps(stepLength: DozeSpacing.xl, onStep: onStep)
            .onTapGesture(perform: onTap)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Time to fall asleep")
            .accessibilityValue("\(minutes) minutes")
            .accessibilityHint("Swipe up or down to change it by 5 minutes.")
            .accessibilityAction(.default, onTap)
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: onStep(1)
                case .decrement: onStep(-1)
                @unknown default: break
                }
            }

            LatencyScale(selected: minutes, onSelect: onSelect)
                .padding(.top, DozeSpacing.xs)

            Text("Added before every plan on Wake-up and Bedtime")
                .font(.footnote)
                .foregroundStyle(.dozeTextSecondary)
                .multilineTextAlignment(.center)
                .padding(.top, DozeSpacing.s)
        }
    }
}

/// 0–60 min every 5, the chosen one in gold: shows the range and hints that the
/// number above moves.
private struct LatencyScale: View {
    let selected: Int
    let onSelect: (Int) -> Void

    @State private var width: CGFloat = 0

    var body: some View {
        VStack(spacing: DozeSpacing.xs) {
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(LatencyScaleGeometry.marks, id: \.self) { minutes in
                    let isSelected = minutes == selected
                    Rectangle()
                        .fill(isSelected ? Color.dozeAccent : .dozeStroke)
                        .frame(width: isSelected ? 2 : 1, height: isSelected ? 16 : (minutes % 30 == 0 ? 12 : 8))
                        .frame(maxWidth: .infinity)
                }
            }
            // Each number centered under its own mark, on the same 13 slots as the marks.
            // "min" hangs after the 60 so it doesn't pull the number off its mark.
            HStack(spacing: 0) {
                ForEach(LatencyScaleGeometry.marks, id: \.self) { minutes in
                    Group {
                        if minutes == SleepPreferences.latencyRange.upperBound {
                            Text("\(minutes)")
                                .overlay(alignment: .trailing) {
                                    Text("min")
                                        .fixedSize()
                                        .alignmentGuide(.trailing) { $0[.leading] - 2 }
                                }
                        } else if minutes % 30 == 0 {
                            Text("\(minutes)")
                        } else {
                            Color.clear.frame(height: 0)
                        }
                    }
                    .fixedSize()
                    .frame(maxWidth: .infinity)
                }
            }
            .font(.caption2)
            .monospacedDigit()
            .foregroundStyle(.dozeTextTertiary)
        }
        .frame(maxWidth: 240)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        // Touch a mark or slide along the scale, like a slider; at least 44 pt tall to hit.
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    let minutes = LatencyScaleGeometry(width: width).minutes(at: value.location.x)
                    if minutes != selected { onSelect(minutes) }
                }
        )
        // VoiceOver adjusts the hero number above instead.
        .accessibilityHidden(true)
    }
}

private struct LatencyWheelSheet: View {
    @Binding var selection: Int
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: DozeSpacing.l) {
            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .fontWeight(.semibold)
                    .foregroundStyle(.dozeAccent)
            }
            .frame(minHeight: 44)

            Text("How long do you take to fall asleep?")
                .font(.headline)
                .foregroundStyle(.dozeTextPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)

            Picker("Time to fall asleep", selection: $selection) {
                ForEach(Array(stride(from: 0, through: SleepPreferences.latencyRange.upperBound, by: SleepPreferences.latencyStep)), id: \.self) { minutes in
                    Text("\(minutes) min").tag(minutes)
                }
            }
            .pickerStyle(.wheel)
            .labelsHidden()
        }
        .padding(.horizontal, DozeSpacing.screenMargin)
        .padding(.top, DozeSpacing.l)
        .presentationDetents([.medium])
        .presentationBackground(.dozeBackground)
        .presentationCornerRadius(DozeRadius.l)
    }
}

// MARK: - Usual plan

private struct PlanCard: View {
    let viewModel: SettingsViewModel

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Usual plan")
                    .foregroundStyle(.dozeTextPrimary)
                Text(viewModel.planText)
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(.dozeTextSecondary)
                    .contentTransition(.numericText())
            }
            .accessibilityElement(children: .combine)

            Spacer(minLength: DozeSpacing.m)

            StepperCapsule(
                canDecrease: viewModel.canDecreasePlan,
                canIncrease: viewModel.canIncreasePlan,
                onDecrease: { viewModel.changePlan(by: -1) },
                onIncrease: { viewModel.changePlan(by: 1) }
            )
        }
        .padding(.horizontal, DozeSpacing.l)
        .padding(.vertical, DozeSpacing.m)
        .background(.dozeSurface, in: RoundedRectangle(cornerRadius: DozeRadius.m, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Usual plan")
        .accessibilityValue(viewModel.planText)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: viewModel.changePlan(by: 1)
            case .decrement: viewModel.changePlan(by: -1)
            @unknown default: break
            }
        }
    }
}

private struct StepperCapsule: View {
    let canDecrease: Bool
    let canIncrease: Bool
    let onDecrease: () -> Void
    let onIncrease: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            step("minus", label: "Fewer cycles", isEnabled: canDecrease, action: onDecrease)
            Rectangle().fill(.dozeStroke).frame(width: 0.5, height: 16)
            step("plus", label: "More cycles", isEnabled: canIncrease, action: onIncrease)
        }
        .background(.dozeSurfaceHigh, in: Capsule())
    }

    private func step(_ symbol: String, label: String, isEnabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isEnabled ? Color.dozeTextPrimary : .dozeTextTertiary)
                .frame(width: 44, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(label)
        .accessibilityIdentifier(symbol)
    }
}

// MARK: - Your data

private struct DataSection: View {
    let viewModel: SettingsViewModel
    let onImport: () -> Void
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DozeSpacing.m) {
            // Side by side when it fits; with large text the privacy line goes under the header.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    SectionHeader("Your data")
                    Spacer(minLength: DozeSpacing.m)
                    storageLine.fixedSize()
                }
                VStack(alignment: .leading, spacing: DozeSpacing.xs) {
                    SectionHeader("Your data")
                    storageLine
                }
            }

            SettingsCard {
                exportRow
                CardDivider()
                Button(action: onImport) {
                    ActionRow(icon: "square.and.arrow.down", title: "Import nights")
                }
                .buttonStyle(.plain)
                CardDivider()
                Button(action: onDelete) {
                    ActionRow(icon: "trash", title: "Delete all nights", isEnabled: viewModel.hasNights, isDestructive: true)
                }
                .buttonStyle(.plain)
                .disabled(!viewModel.hasNights)
            }
        }
    }

    private var storageLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: DozeSpacing.xs) {
            Image(systemName: "lock")
                .imageScale(.small)
                .accessibilityHidden(true)
            Text(viewModel.storageText)
                .monospacedDigit()
        }
        .font(.footnote)
        .foregroundStyle(.dozeTextSecondary)
    }

    /// Tap exports every night; holding offers a range (hidden).
    private var exportRow: some View {
        ShareLink(item: export(.allNights), preview: SharePreview(viewModel.exportFilename)) {
            ActionRow(icon: "square.and.arrow.up", title: "Export nights", detail: "CSV", isEnabled: viewModel.hasNights)
        }
        .buttonStyle(.plain)
        .disabled(!viewModel.hasNights)
        .contextMenu {
            if viewModel.hasNights {
                ForEach(SettingsViewModel.ExportRange.allCases, id: \.self) { range in
                    ShareLink(range.title, item: export(range), preview: SharePreview(viewModel.exportFilename))
                }
            }
        }
    }

    private func export(_ range: SettingsViewModel.ExportRange) -> NightsExport {
        let viewModel = viewModel
        return NightsExport(filename: viewModel.exportFilename) {
            try await viewModel.exportCSV(range: range)
        }
    }
}

/// The CSV is written only when you actually share it.
struct NightsExport: Transferable {
    let filename: String
    let makeCSV: @Sendable () async throws -> String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { export in
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent(export.filename)
                .appendingPathExtension(SleepRecordCSV.fileExtension)
            try await export.makeCSV().write(to: url, atomically: true, encoding: .utf8)
            return SentTransferredFile(url)
        }
    }
}

// MARK: - About

private struct AboutSection: View {
    let sinceText: String?
    let onOpen: () -> Void

    /// Hidden: holding the row shows since when you log and the cycles you have completed.
    @GestureState private var isHolding = false

    private var isRevealed: Bool { isHolding && sinceText != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: DozeSpacing.m) {
            SectionHeader("About")

            SettingsCard {
                ZStack(alignment: .leading) {
                    ActionRow(icon: "moon.stars", title: "How cycles work", showsChevron: true)
                        .opacity(isRevealed ? 0 : 1)
                    ActionRow(icon: "sparkle", title: sinceText ?? "", isHighlighted: true)
                        .opacity(isRevealed ? 1 : 0)
                }
                .animation(.dozeSnappy, value: isRevealed)
                .contentShape(Rectangle())
                .onTapGesture(perform: onOpen)
                .gesture(
                    LongPressGesture(minimumDuration: 0.4)
                        .sequenced(before: DragGesture(minimumDistance: 0))
                        .updating($isHolding) { value, state, _ in
                            if case .second(true, _) = value { state = true }
                        }
                )
                .sensoryFeedback(.selection, trigger: isRevealed) { _, revealed in revealed }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("How cycles work")
                .accessibilityValue(sinceText ?? "")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction(.default, onOpen)

                CardDivider()

                Link(destination: DozeLinks.privacyPolicy) {
                    ActionRow(icon: "hand.raised", title: "Privacy Policy", opensExternally: true)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens in Safari")
            }

            Text("Doze \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")")
                .font(.footnote)
                .foregroundStyle(.dozeTextTertiary)
                .frame(maxWidth: .infinity)
                .padding(.top, DozeSpacing.s)
        }
    }
}

private struct CyclesGuideSheet: View {
    let latencyMinutes: Int
    let planText: String

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DozeSpacing.l) {
                HStack {
                    Spacer()
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .foregroundStyle(.dozeAccent)
                }
                .frame(minHeight: 44)

                Image("doze_moon_transparent")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 96, height: 96)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)

                Text("How cycles work")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.dozeTextPrimary)

                VStack(alignment: .leading, spacing: DozeSpacing.m) {
                    Text("Sleep comes in cycles of about 90 minutes. Waking up at the end of one feels lighter than waking up in the middle of it.")
                    Text("Doze plans whole cycles and adds the time you take to fall asleep, so your alarm lands between two of them.")
                    Text("Most adults feel best after 5 or 6 cycles: 7 h 30 min to 9 h.")
                }
                .font(.body)
                .foregroundStyle(.dozeTextSecondary)

                VStack(alignment: .leading, spacing: DozeSpacing.xs) {
                    Text("Your settings")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.dozeTextTertiary)
                    Text("\(latencyMinutes) min to fall asleep · \(planText)")
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(.dozeTextPrimary)
                }
                .padding(DozeSpacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.dozeSurface, in: RoundedRectangle(cornerRadius: DozeRadius.m, style: .continuous))
            }
            .padding(.horizontal, DozeSpacing.screenMargin)
            .padding(.top, DozeSpacing.l)
            .padding(.bottom, DozeSpacing.xxl)
        }
        .presentationDetents([.large])
        .presentationBackground(.dozeBackground)
        .presentationCornerRadius(DozeRadius.l)
    }
}

// MARK: - Shared pieces

private struct SectionHeader: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.headline)
            .foregroundStyle(.dozeTextPrimary)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct SettingsCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .background(.dozeSurface)
            .clipShape(RoundedRectangle(cornerRadius: DozeRadius.m, style: .continuous))
    }
}

private struct CardDivider: View {
    var body: some View {
        Rectangle().fill(.dozeStroke).frame(height: 0.5).padding(.leading, DozeSpacing.l)
    }
}

private struct ActionRow: View {
    let icon: String
    let title: String
    var detail: String? = nil
    var isEnabled = true
    var isDestructive = false
    var showsChevron = false
    /// A link that leaves the app (Safari): an arrow instead of the chevron.
    var opensExternally = false
    /// The hidden detail on About, in gold.
    var isHighlighted = false

    private var iconColor: Color {
        guard isEnabled else { return .dozeTextTertiary }
        if isDestructive { return .dozeError }
        return isHighlighted ? .dozeAccent : .dozeTextSecondary
    }

    private var titleColor: Color {
        guard isEnabled else { return .dozeTextTertiary }
        return isDestructive ? .dozeError : .dozeTextPrimary
    }

    var body: some View {
        HStack(spacing: DozeSpacing.m) {
            Image(systemName: icon)
                .font(.body)
                .foregroundStyle(iconColor)
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(title)
                .foregroundStyle(titleColor)
                .monospacedDigit()
            Spacer(minLength: DozeSpacing.s)
            if let detail {
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.dozeTextTertiary)
            }
            if showsChevron || opensExternally {
                Image(systemName: opensExternally ? "arrow.up.right" : "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.dozeTextTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, DozeSpacing.l)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }
}

#Preview {
    SettingsView()
        .modelContainer(for: SleepRecord.self, inMemory: true)
        .preferredColorScheme(.dark)
}
