//
//  TimeWheelSheet.swift
//  Doze
//

import SwiftUI

/// Half-height sheet with a time wheel, opened by tapping a hero time.
/// Wake-up asks for the bedtime ("Reset to now" on the left); Bedtime asks for the wake-up time.
struct TimeWheelSheet: View {
    /// A quiet text button on the left of "Done".
    struct SecondaryAction {
        let title: String
        let isEnabled: Bool
        let action: () -> Void
    }

    let title: String
    /// Name of the wheel for VoiceOver, e.g. "Bedtime".
    let label: String
    @Binding var selection: Date
    var secondaryAction: SecondaryAction?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: DozeSpacing.l) {
            HStack {
                if let secondaryAction {
                    Button(secondaryAction.title) {
                        secondaryAction.action()
                        dismiss()
                    }
                    .foregroundStyle(secondaryAction.isEnabled ? .dozeTextSecondary : .dozeTextTertiary)
                    .disabled(!secondaryAction.isEnabled)
                }

                Spacer()

                Button("Done") { dismiss() }
                    .fontWeight(.semibold)
                    .foregroundStyle(.dozeAccent)
            }
            .frame(minHeight: 44)

            Text(title)
                .font(.headline)
                .foregroundStyle(.dozeTextPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)

            DatePicker(label, selection: $selection, displayedComponents: .hourAndMinute)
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
