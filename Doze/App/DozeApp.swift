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
        #if DEBUG
        // `-sampleNights full|partial|empty` uses an in-memory store with a realistic week, for screenshots.
        let sample = UserDefaults.standard.string(forKey: "sampleNights").flatMap(SampleNights.init(rawValue:))
        let usesSample = sample != nil
        #else
        let usesSample = false
        #endif
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: usesSample)

        do {
            let container = try ModelContainer(for: schema, configurations: [modelConfiguration])
            #if DEBUG
            sample?.insert(into: container.mainContext)
            #endif
            return container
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
