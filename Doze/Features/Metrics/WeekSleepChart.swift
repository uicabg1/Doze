//
//  WeekSleepChart.swift
//  Doze
//

import SwiftUI
import Charts

/// The week's sleep as bars, with a grid line every 90 minutes (one per cycle) and a dashed
/// line at the plan. Bars are neutral; gold marks the one night in focus: the selected one,
/// or today when nothing is selected. A day with no record is a small dot.
///
/// Tap a day to show it in the hero; tap it again to open it. Touch and hold, then slide,
/// to move across the week (a plain vertical swipe still scrolls the page).
struct WeekSleepChart: View {
    struct Day: Identifiable {
        let day: Date
        /// Hours asleep, or `nil` when the night was not logged.
        let hours: Double?
        var id: Date { day }
    }

    let days: [Day]
    /// The night in focus: the selected one, or today.
    let highlighted: Date?
    let selected: Date?
    let planHours: Double
    let planCycles: Int
    /// What VoiceOver reads for the chart: the night in the hero.
    let accessibilityValue: String
    let onSelect: (Date) -> Void
    /// A second tap on the selected day.
    let onOpen: (Date) -> Void

    /// The chart's height; tall enough for 9 h with room for the plan's label.
    static let height: CGFloat = 180

    private static let english = Locale(identifier: "en_US")

    var body: some View {
        Chart {
            ForEach(days) { day in
                if let hours = day.hours {
                    BarMark(
                        x: .value("Day", day.day, unit: .day),
                        y: .value("Asleep", hours),
                        width: .ratio(0.55)
                    )
                    .foregroundStyle(day.day == highlighted ? Color.dozeAccent : Color.dozeSurfaceHigh)
                } else {
                    PointMark(x: .value("Day", day.day, unit: .day), y: .value("Asleep", 0.2))
                        .symbol(.circle)
                        .symbolSize(day.day == highlighted ? 48 : 24)
                        .foregroundStyle(day.day == highlighted ? Color.dozeAccent : Color.dozeStroke)
                }
            }

            RuleMark(y: .value("Plan", planHours))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                .foregroundStyle(Color.dozeTextTertiary)
                .annotation(position: .top, alignment: .leading, spacing: DozeSpacing.xs) {
                    Text("\(planCycles) cycles")
                        .font(.caption2)
                        .foregroundStyle(.dozeTextTertiary)
                }
        }
        .chartYScale(domain: 0...9.5)
        .chartYAxis {
            // A grid line every 90 minutes: one per sleep cycle.
            AxisMarks(position: .trailing, values: [3, 4.5, 6, 7.5, 9]) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    .foregroundStyle(Color.dozeStroke)
                AxisValueLabel {
                    if let hours = value.as(Double.self) {
                        Text(Self.hoursLabel(hours))
                            .font(.caption2)
                            .foregroundStyle(.dozeTextTertiary)
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .day)) { value in
                AxisValueLabel(centered: true) {
                    if let date = value.as(Date.self) {
                        Text(date, format: .dateTime.weekday(.narrow).locale(Self.english))
                            .font(.caption)
                            .foregroundStyle(isHighlighted(date) ? .dozeAccent : .dozeTextTertiary)
                    }
                }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                Rectangle()
                    .fill(.clear)
                    .contentShape(Rectangle())
                    .onTapGesture { location in
                        guard let day = day(atX: location.x, proxy: proxy, geometry: geometry) else { return }
                        if day == selected { onOpen(day) } else { onSelect(day) }
                    }
                    .gesture(scrub(proxy: proxy, geometry: geometry))
            }
        }
        // The highlight moves without animating: Swift Charts flickers when it animates a mark's
        // color (the old bar flashes gold again), and the axis letters can't animate anyway.
        // The hero above carries the motion.
        .transaction { $0.animation = nil }
        // Axis labels stay small so they never overlap; the hero and the rows carry the values.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .frame(height: Self.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sleep this week")
        .accessibilityValue(accessibilityValue)
        .accessibilityHint("Swipe up or down to move between nights")
        .accessibilityAdjustableAction { direction in
            let index = days.firstIndex { $0.day == selected } ?? days.count
            let next = switch direction {
            case .increment: min(index + 1, days.count - 1)
            case .decrement: max(index - 1, 0)
            @unknown default: index
            }
            if days.indices.contains(next) { onSelect(days[next].day) }
        }
        .accessibilityAction(named: "Edit night") {
            if let selected { onOpen(selected) }
        }
    }

    private func isHighlighted(_ date: Date) -> Bool {
        guard let highlighted else { return false }
        return Calendar.current.isDate(date, inSameDayAs: highlighted)
    }

    private static func hoursLabel(_ hours: Double) -> String {
        let whole = Int(hours)
        return hours == Double(whole) ? "\(whole) h" : "\(whole) h 30"
    }

    // MARK: Touch

    /// Touch and hold, then slide, to scrub the week. Holding first leaves vertical swipes to the page.
    private func scrub(proxy: ChartProxy, geometry: GeometryProxy) -> some Gesture {
        LongPressGesture(minimumDuration: 0.2)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .onChanged { value in
                if case .second(true, let drag?) = value,
                   let day = day(atX: drag.location.x, proxy: proxy, geometry: geometry),
                   day != selected {
                    onSelect(day)
                }
            }
    }

    private func day(atX x: CGFloat, proxy: ChartProxy, geometry: GeometryProxy) -> Date? {
        guard let plot = proxy.plotFrame,
              let first = days.first?.day, let last = days.last?.day else { return nil }
        let origin = geometry[plot].origin
        guard let date: Date = proxy.value(atX: x - origin.x) else { return nil }
        let day = Calendar.current.startOfDay(for: date)
        return min(max(day, first), last)
    }
}
