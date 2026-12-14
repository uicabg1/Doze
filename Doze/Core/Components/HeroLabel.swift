//
//  HeroLabel.swift
//  Doze
//

import SwiftUI

/// Small caps label above a hero time, saying what the time is for
/// ("SET YOUR ALARM FOR" on Wake-up, "WAKE UP AT" on Bedtime).
/// Hidden from VoiceOver: the hero time already speaks its own name.
struct HeroLabel: View {
    private let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .tracking(1.5)
            .foregroundStyle(.dozeTextSecondary)
            .accessibilityHidden(true)
    }
}
