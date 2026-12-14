//
//  EngravedShapes.swift
//  Doze
//

import SwiftUI

/// Small motifs from the illustration vocabulary (`illustration-style.md`),
/// drawn in code so the UI and the ambient skies share them.
enum EngravedShapes {
    /// Point at `distance` from `origin`; angle 0 points straight up.
    static func point(from origin: CGPoint, angle: Angle, distance: Double) -> CGPoint {
        CGPoint(
            x: origin.x + sin(angle.radians) * distance,
            y: origin.y - cos(angle.radians) * distance
        )
    }

    /// Engraving-style star: four long points with a narrow waist.
    static func fourPointStar(center: CGPoint, radius: Double) -> Path {
        let waist = radius * 0.28
        var path = Path()
        for step in 0..<8 {
            let distance = step.isMultiple(of: 2) ? radius : waist
            let point = point(from: center, angle: .degrees(Double(step) * 45), distance: distance)
            if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

/// A four-point star filling its frame.
struct FourPointStar: Shape {
    func path(in rect: CGRect) -> Path {
        EngravedShapes.fourPointStar(center: CGPoint(x: rect.midX, y: rect.midY), radius: min(rect.width, rect.height) / 2)
    }
}

/// A crescent moon filling its frame, lit on the left.
struct Crescent: Shape {
    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let moon = CGRect(x: rect.midX - side / 2, y: rect.midY - side / 2, width: side, height: side)
        // The shadow: the same disc nudged up and to the right.
        let shadow = moon.offsetBy(dx: side * 0.32, dy: -side * 0.12)
        return Path(ellipseIn: moon).subtracting(Path(ellipseIn: shadow))
    }
}
