//
//  DozeLinksTests.swift
//  DozeTests
//

import Testing
import Foundation
@testable import Doze

struct DozeLinksTests {

    @Test("The privacy policy points to the published page over HTTPS")
    func privacyPolicyURL() {
        let url = DozeLinks.privacyPolicy
        #expect(url.scheme == "https")
        #expect(url.host() == "uicabg1.github.io")
        #expect(url.path() == "/Doze/privacy.html")
    }
}
