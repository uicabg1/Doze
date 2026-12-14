//
//  NightRow.swift
//  Doze
//

import SwiftUI

/// One night in a list: "Sat 12 / 12:45 a.m. → 9:10 a.m." on the left, the time asleep and
/// a small battery on the right. A day with no record reads "Not logged" with a gold "Add".
struct NightRow: View {
    struct Content {
        let bedTime: String
        let wakeTime: String
        let duration: String
        let energy: EnergyLevel?
    }

    let dayText: String
    /// `nil` for a day that was not logged.
    let content: Content?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // With accessibility text sizes the duration and battery go under the times.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DozeSpacing.s))
            : AnyLayout(HStackLayout(alignment: .center, spacing: DozeSpacing.m))

        layout {
            VStack(alignment: .leading, spacing: DozeSpacing.xs / 2) {
                Text(dayText)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(content == nil ? .dozeTextTertiary : .dozeTextPrimary)
                if let content {
                    // Never breaks a time: if both don't fit on one line, the wake-up time goes below.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: DozeSpacing.xs) {
                            Text(content.bedTime).fixedSize()
                            arrow
                            Text(content.wakeTime).fixedSize()
                        }
                        VStack(alignment: .leading, spacing: 0) {
                            Text(content.bedTime).fixedSize()
                            HStack(spacing: DozeSpacing.xs) {
                                arrow
                                Text(content.wakeTime).fixedSize()
                            }
                        }
                    }
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(.dozeTextSecondary)
                } else {
                    Text("Not logged")
                        .font(.footnote)
                        .foregroundStyle(.dozeTextTertiary)
                }
            }

            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: DozeSpacing.s)
            }

            HStack(spacing: DozeSpacing.m) {
                if let content {
                    Text(content.duration)
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(.dozeTextPrimary)
                        .fixedSize()
                    RowBattery(level: content.energy)
                } else {
                    Text("Add")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.dozeAccent)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, DozeSpacing.l)
        .padding(.vertical, DozeSpacing.m)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(dayText)
        .accessibilityValue(accessibilityValue)
        .accessibilityHint(content == nil ? "Adds this night" : "Opens the night to edit it")
        .accessibilityAddTraits(.isButton)
    }

    private var arrow: some View {
        Image(systemName: "arrow.right")
            .imageScale(.small)
            .foregroundStyle(.dozeTextTertiary)
    }

    private var accessibilityValue: String {
        guard let content else { return "Not logged" }
        let energy = content.energy.map { ", energy \($0.accessibilityValue)" } ?? ""
        return "\(content.bedTime) to \(content.wakeTime), \(content.duration) asleep\(energy)"
    }
}

/// Row-sized engraved battery (34 × 16) for a night's energy.
struct RowBattery: View {
    let level: EnergyLevel?

    var body: some View {
        EnergyBattery(
            filled: level?.rawValue ?? 0,
            outline: .dozeStroke,
            lineWidth: 1.2,
            inset: 2,
            gap: 1.5,
            cornerRadius: DozeRadius.xs
        )
        .frame(width: 34, height: 16)
        .animation(.dozeSnappy, value: level)
        .accessibilityHidden(true)
    }
}

#Preview {
    VStack(spacing: 0) {
        NightRow(dayText: "Sat 12", content: .init(
            bedTime: "12:45 AM", wakeTime: "9:10 AM", duration: "8 h 10 min", energy: .charged
        ))
        NightRow(dayText: "Fri 11", content: nil)
    }
    .background(.dozeSurface)
    .padding()
    .background(.dozeCanvas)
    .preferredColorScheme(.dark)
}
