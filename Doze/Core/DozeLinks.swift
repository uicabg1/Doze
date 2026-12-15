//
//  DozeLinks.swift
//  Doze
//

import Foundation

/// Pages of the Doze website. Doze never loads them itself: they open in Safari (ADR-003).
enum DozeLinks {
    static let privacyPolicy = URL(string: "https://uicabg1.github.io/Doze/privacy.html")!
}
