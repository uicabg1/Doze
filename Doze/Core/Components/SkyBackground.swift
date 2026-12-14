//
//  SkyBackground.swift
//  Doze
//

import SwiftUI

/// Full-screen sky behind the hero illustration: a soft vertical gradient that
/// melts into the canvas. Only for Wake-up (dawn) and Bedtime (night).
struct SkyBackground: View {
    enum Kind {
        case dawn
        case night
    }

    let kind: Kind

    private var top: Color {
        switch kind {
        case .dawn: .dozeSkyDawnTop
        case .night: .dozeSkyNightTop
        }
    }

    private var middle: Color {
        switch kind {
        case .dawn: .dozeSkyDawnMid
        case .night: .dozeSkyNightMid
        }
    }

    var body: some View {
        LinearGradient(
            stops: [
                .init(color: top, location: 0),
                .init(color: middle, location: 0.38),
                .init(color: .dozeCanvas, location: 0.62),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }
}

#Preview("Dawn") {
    SkyBackground(kind: .dawn)
}

#Preview("Night") {
    SkyBackground(kind: .night)
}
