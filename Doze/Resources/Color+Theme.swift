//
//  Color+Theme.swift
//  Doze
//
//  Created by Gadiel Uicab on 08/11/26.
//

import Foundation
import SwiftUI

extension ShapeStyle where Self == Color {
    /// Darker (#1E1E1E)
    static var dozeBackground: Color {
        Color(red: 30/255, green: 30/255, blue: 30/255)
    }
    
    /// Gold (#E9B71A)
    static var dozeAccent: Color {
        Color(red: 233/255, green: 183/255, blue: 26/255)
    }
}
