//
//  DozeApp.swift
//  Doze
//
//  Created by Gadiel Uicab on 22/09/26.
//

import SwiftUI
import SwiftData

@main
struct DozeApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            SleepRecord.self,
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            MainTabView()
        }
        .modelContainer(sharedModelContainer)
    }
}
