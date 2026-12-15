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

    init() {
        // Answer notifications from launch on: "I'm up" may be what opened the app.
        let container = sharedModelContainer
        let alarm = AlarmState.shared
        alarm.logNight = { confirmation in
            try SleepLogStore(context: container.mainContext).saveWakeUp(
                bedTime: confirmation.bedTime,
                wakeTime: confirmation.wakeTime,
                latencyMinutes: confirmation.latencyMinutes
            )
        }
        alarm.manager.becomeDelegate()
        alarm.refresh()
    }

    var body: some Scene {
        WindowGroup {
            MainTabView()
        }
        .modelContainer(sharedModelContainer)
    }
}
