//
//  WakeUpView.swift
//  Doze
//
//  Created by Gadiel Uicab on 08/11/26.
//

import SwiftUI

struct WakeUpView: View {
    var body: some View {
        ZStack {
            RadialGradient(
                colors: [.dozeAccent.opacity(0.18), .clear],
                center: .center,
                startRadius: 10,
                endRadius: 170
            )
            .frame(width: 320, height: 300)
            
            Image("doze_sun_clouds_transparent")
                .resizable()
                .scaledToFit()
                .frame(alignment: .topLeading)
        }
    }
}

#Preview {
    WakeUpView()
        .preferredColorScheme(.dark)
}
