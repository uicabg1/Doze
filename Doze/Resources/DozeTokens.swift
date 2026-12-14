//
//  DozeTokens.swift
//  Doze
//
//  Spacing, radius and motion tokens.
//  Source of truth: `.claude/design/doze-design-system.md` §4 and §7.
//

import SwiftUI

/// 4 pt spacing scale.
enum DozeSpacing {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
    static let xxxl: CGFloat = 48

    /// Horizontal screen margin.
    static let screenMargin: CGFloat = 20
}

/// Continuous corner radii.
enum DozeRadius {
    /// Mini pieces under 24 pt tall (the row battery in Logs).
    static let xs: CGFloat = 4
    static let s: CGFloat = 10
    static let m: CGFloat = 16
    static let l: CGFloat = 24
}

extension Animation {
    /// Selection, toggles, tab bar.
    static let dozeSnappy = Animation.spring(duration: 0.3, bounce: 0.15)
    /// Layout changes and content appearing.
    static let dozeSmooth = Animation.spring(duration: 0.45, bounce: 0)
    /// Cycle arc filling, illustrations.
    static let dozeGentle = Animation.spring(duration: 0.8, bounce: 0)
    /// Replacement for every token above when Reduce Motion is on.
    static let dozeReduced = Animation.easeInOut(duration: 0.2)
}
