//
//  LatencyScaleGeometryTests.swift
//  DozeTests
//

import Testing
import Foundation
@testable import Doze

struct LatencyScaleGeometryTests {

    /// 13 marks (0–60 every 5) in 260 pt: each mark sits in the middle of a 20 pt slot.
    let geometry = LatencyScaleGeometry(width: 260)

    @Test("Touching a mark picks its minutes", arguments: [(10.0, 0), (70.0, 15), (130.0, 30), (250.0, 60)])
    func touchingMark(x: Double, expected: Int) {
        #expect(geometry.minutes(at: x) == expected)
    }

    @Test("Between two marks, the nearest one wins", arguments: [(19.0, 0), (21.0, 5), (78.0, 15), (82.0, 20)])
    func nearestMark(x: Double, expected: Int) {
        #expect(geometry.minutes(at: x) == expected)
    }

    @Test("Sliding past either end stays at 0 or 60", arguments: [(-40.0, 0), (400.0, 60)])
    func clampsAtEnds(x: Double, expected: Int) {
        #expect(geometry.minutes(at: x) == expected)
    }
}
