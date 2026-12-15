//
//  AlarmControl.swift
//  Doze
//

import SwiftUI

/// Gold of the bell and the capsule: the sun's on Wake-up, the moon's on Bedtime.
enum AlarmTheme {
    case dawn, night

    var gold: Color { self == .dawn ? .dozeAccent : .dozeMoonGold }
}

/// The bell beside the screen title (decision 20). Grey: one tap sets the alarm for the
/// screen's plan. Gold: a tap opens a dialog, anchored to the bell, to move or cancel it.
struct AlarmBell: View {
    let model: AlarmControlModel
    let theme: AlarmTheme
    /// What this screen would set right now.
    let plan: AlarmPlan

    var body: some View {
        @Bindable var model = model
        let isSet = model.state.isSet

        Button {
            Task { await model.tapBell(plan) }
        } label: {
            Image(systemName: isSet ? "bell.fill" : "bell")
                .font(.title3)
                .foregroundStyle(isSet ? theme.gold : .dozeTextSecondary)
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: model.successCount)
                .frame(width: 44, height: 44)
                // 60 × 60 pt to touch, 44 pt in the layout: a small glyph at the screen's
                // edge was easy to miss, and the title stays centered.
                .contentShape(Rectangle().inset(by: -DozeSpacing.s))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.success, trigger: model.successCount)
        .accessibilityLabel(isSet ? "Alarm set" : accessibilityAction)
        .accessibilityValue(isSet ? model.dialogTitle() : "")
        .accessibilityHint(isSet ? "Double-tap to move or cancel it" : "")
        .confirmationDialog(model.dialogTitle(), isPresented: $model.isManaging, titleVisibility: .visible) {
            if let move = model.moveTitle(to: plan) {
                Button(move) { Task { await model.move(to: plan) } }
            }
            Button(model.cancelTitle, role: .destructive) { model.cancel() }
        }
    }

    private var accessibilityAction: String {
        let time = model.timeText(plan.wakeTime)
        return plan.includesBedtimeReminder ? "Set alarm for \(time) and a bedtime reminder" : "Set alarm for \(time)"
    }
}

/// The capsule that confirms the alarm under the cycle arc, pushing the screen up while
/// it shows. Without permission it says so and opens the app's notification settings.
struct AlarmToast: View {
    let model: AlarmControlModel
    let theme: AlarmTheme

    @Environment(\.openURL) private var openURL

    var body: some View {
        Group {
            if model.toast == .notificationsOff {
                Button {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                } label: {
                    fitting(icon: "bell.slash")
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens Doze's notification settings")
            } else {
                fitting(icon: model.toast == .failed ? "exclamationmark.circle" : "bell.fill")
            }
        }
        .onAppear { AccessibilityNotification.Announcement(model.toastText()).post() }
    }

    /// The whole line, or its first part when the text is too large for one line.
    private func fitting(icon: String) -> some View {
        ViewThatFits(in: .horizontal) {
            capsule(model.toastText(), icon: icon)
            capsule(model.toastText(compact: true), icon: icon)
        }
    }

    private func capsule(_ text: String, icon: String) -> some View {
        HStack(spacing: DozeSpacing.s) {
            Image(systemName: icon)
                .foregroundStyle(theme.gold)
            Text(text)
                .foregroundStyle(.dozeTextPrimary)
        }
        .font(.subheadline.weight(.semibold))
        .monospacedDigit()
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, DozeSpacing.l)
        .frame(minHeight: 36)
        .background(Capsule().fill(.dozeSurface))
        .overlay { Capsule().strokeBorder(.dozeGoldMuted, lineWidth: 1) }
        .accessibilityElement(children: .combine)
    }
}

extension AnyTransition {
    /// Content appearing: opacity + 8 pt (motion.md), never from scale 0.
    static var alarmToast: AnyTransition { .opacity.combined(with: .offset(y: DozeSpacing.s)) }
}
