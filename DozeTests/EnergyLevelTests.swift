//
//  EnergyLevelTests.swift
//  DozeTests
//

import Testing
@testable import Doze

struct EnergyLevelTests {

    @Test("Levels run from 1 to 5 in order")
    func levelsRunFromOneToFive() {
        #expect(EnergyLevel.allCases.map(\.rawValue) == [1, 2, 3, 4, 5])
    }

    @Test("Each level has a calm, one-word name")
    func eachLevelHasAName() {
        #expect(EnergyLevel.allCases.map(\.title) == ["Drained", "Groggy", "Okay", "Rested", "Charged"])
    }

    @Test("VoiceOver reads the level and its name")
    func accessibilityValueReadsLevelAndName() {
        #expect(EnergyLevel.rested.accessibilityValue == "4 of 5, Rested")
    }

    @Test("Stepping stays within 1 and 5")
    func steppingIsClamped() {
        #expect(EnergyLevel.okay.next == .rested)
        #expect(EnergyLevel.charged.next == .charged)
        #expect(EnergyLevel.okay.previous == .groggy)
        #expect(EnergyLevel.drained.previous == .drained)
    }

    @Test("A stored integer maps back to a level only when valid")
    func storedValueMapsBack() {
        #expect(EnergyLevel(rawValue: 4) == .rested)
        #expect(EnergyLevel(rawValue: 0) == nil)
        #expect(EnergyLevel(rawValue: 6) == nil)
    }
}
