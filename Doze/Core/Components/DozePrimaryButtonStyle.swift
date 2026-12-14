//
//  DozePrimaryButtonStyle.swift
//  Doze
//

import SwiftUI

/// The one gold button of a screen: a full-width capsule, 52 pt tall, dark text on gold.
/// Pressed: 0.97 scale and deeper gold. Disabled: a quiet `dozeSurface` capsule.
struct DozePrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(isEnabled ? .dozeOnAccent : .dozeTextTertiary)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(
                Capsule().fill(isEnabled ? (configuration.isPressed ? .dozeGoldDeep : .dozeAccent) : .dozeSurface)
            )
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(reduceMotion ? .dozeReduced : .dozeSnappy, value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == DozePrimaryButtonStyle {
    static var dozePrimary: DozePrimaryButtonStyle { DozePrimaryButtonStyle() }
}
