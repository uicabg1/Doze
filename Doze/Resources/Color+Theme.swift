//
//  Color+Theme.swift
//  Doze
//
//  Created by Gadiel Uicab on 08/11/26.
//

import Foundation
import SwiftUI

/// Doze color tokens. Source of truth: `.claude/design/doze-design-system.md` §2.
extension ShapeStyle where Self == Color {

    // MARK: Surfaces (deepest to most elevated)

    /// Screen background, warm charcoal (#201E1A)
    static var dozeCanvas: Color { Color(red: 32/255, green: 30/255, blue: 26/255) }

    /// Tab bar, bars and sheets (#292723)
    static var dozeBackground: Color { Color(red: 41/255, green: 39/255, blue: 35/255) }

    /// Cards, text fields and list rows (#34332F)
    static var dozeSurface: Color { Color(red: 52/255, green: 51/255, blue: 47/255) }

    /// Pressed or selected element inside a card (#41403C)
    static var dozeSurfaceHigh: Color { Color(red: 65/255, green: 64/255, blue: 60/255) }

    /// 1 pt borders, separators and the horizon line (#4F4D48)
    static var dozeStroke: Color { Color(red: 79/255, green: 77/255, blue: 72/255) }

    // MARK: Sky (only behind the hero illustration)

    /// Top of the Wake-up dawn sky, amber (#443524)
    static var dozeSkyDawnTop: Color { Color(red: 68/255, green: 53/255, blue: 36/255) }

    /// Dawn sky fading into the canvas (#2C261F)
    static var dozeSkyDawnMid: Color { Color(red: 44/255, green: 38/255, blue: 31/255) }

    /// Top of the Bedtime night sky (#0E0D0A)
    static var dozeSkyNightTop: Color { Color(red: 14/255, green: 13/255, blue: 10/255) }

    /// Night sky fading into the canvas (#17150F)
    static var dozeSkyNightMid: Color { Color(red: 23/255, green: 21/255, blue: 15/255) }

    // MARK: Gold (accent)

    /// Gold (#E9B71A)
    static var dozeAccent: Color {
        Color(red: 233/255, green: 183/255, blue: 26/255)
    }

    /// Highlights and gradient tips (#F2CD6F)
    static var dozeGoldLight: Color { Color(red: 242/255, green: 205/255, blue: 111/255) }

    /// Gradient end and pressed gold button (#BC9200)
    static var dozeGoldDeep: Color { Color(red: 188/255, green: 146/255, blue: 0/255) }

    /// Empty progress tracks and low-emphasis gold strokes (#987500)
    static var dozeGoldMuted: Color { Color(red: 152/255, green: 117/255, blue: 0/255) }

    /// Soft selection background (gold at 12%)
    static var dozeGoldWash: Color { dozeAccent.opacity(0.12) }

    /// Softer moonlight gold from the moon illustration, for night themes (#E9C46A)
    static var dozeMoonGold: Color { Color(red: 233/255, green: 196/255, blue: 106/255) }

    // MARK: Text

    /// Titles, values and body (#F4F2EC)
    static var dozeTextPrimary: Color { Color(red: 244/255, green: 242/255, blue: 236/255) }

    /// Labels and subtitles (#B9B7B2)
    static var dozeTextSecondary: Color { Color(red: 185/255, green: 183/255, blue: 178/255) }

    /// Placeholders and metadata (#888682)
    static var dozeTextTertiary: Color { Color(red: 136/255, green: 134/255, blue: 130/255) }

    /// Text and icons on top of gold (#1E1E1E)
    static var dozeOnAccent: Color { Color(red: 30/255, green: 30/255, blue: 30/255) }

    // MARK: Semantic (states only, never a second accent)

    /// High energy, record saved (#76C788)
    static var dozeSuccess: Color { Color(red: 118/255, green: 199/255, blue: 136/255) }

    /// Little sleep (#F4A34B)
    static var dozeWarning: Color { Color(red: 244/255, green: 163/255, blue: 75/255) }

    /// Validation errors and destructive actions (#EA6A64)
    static var dozeError: Color { Color(red: 234/255, green: 106/255, blue: 100/255) }

    /// "Night" data in charts, sparingly (#7EA9D5)
    static var dozeNight: Color { Color(red: 126/255, green: 169/255, blue: 213/255) }
}
