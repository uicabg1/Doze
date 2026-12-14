//
//  PageVisibility.swift
//  Doze
//

import SwiftUI

extension EnvironmentValues {
    /// False while a tab's page is hidden behind the selected one. Every page
    /// stays alive (to keep its state), so animated skies use this to pause.
    @Entry var isPageVisible: Bool = true
}
