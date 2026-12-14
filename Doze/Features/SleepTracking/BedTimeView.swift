//
//  BedTimeView.swift
//  Doze
//
//  Created by Gadiel Uicab on 08/11/26.
//

import SwiftUI

struct BedTimeView: View {
    var body: some View {
        Image("doze_moon_transparent")
            .resizable()
            .scaledToFit()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { SkyBackground(kind: .night) }
    }
}

#Preview {
    BedTimeView()
        .preferredColorScheme(.dark)
}
