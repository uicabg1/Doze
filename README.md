# **Doze**

Doze is a native iOS app that helps you plan your sleep around 90-minute sleep cycles and keep a simple daily sleep log. It works completely offline.

## Minimum Viable Product (Version 1.0)

The first version is limited to the following features:

**Core Features (Must Have):**
* **Wake-up Time Calculation:** "If I go to sleep right now, at what time should I wake up to complete n cycles?" The app shows options from 3 to 7 cycles and includes the time needed to fall asleep.
* **Bedtime Reverse Calculation:** "If I want to wake up at 7:00 AM, at what time should I go to sleep?"
* **Wake-up Notification Trigger:** Local iOS notifications scheduled at the target wake-up time. The notification has a confirmation button that logs the wake-up time and creates a basic sleep record.
* **Energy Level Metric:** 1-to-5 rating after waking up to track rest quality, plus an optional note.
* **Sleep Metrics & Historical Logs:** Summary screen with average sleep duration, average energy, average time to fall asleep, daily logs, and a sorted history.
* **Manual Adjustment:** Edit or log past sleep entries manually.
* **100% Offline & Private:** SwiftData local storage with no user account and no external server.

**Out of Scope:**
* Apple Health or external hardware (Apple Watch) integration.
* Native system alarm override/interruption (the app uses local alert notifications instead).
* External server sync or social features.
* Complex statistical charts (planned for future versions).

## Tech Stack

* **Language:** Swift 6
* **User Interface:** SwiftUI (following Apple Human Interface Guidelines)
* **Data Persistence:** SwiftData (local SQLite engine)
* **Frameworks:** `UserNotifications` (local alerts)
* **Testing:** Swift Testing
* **Target Platform:** iOS 17+ / iPhone

## Architecture

The project follows the **MVVM (Model-View-ViewModel)** pattern, as recorded in [ADR-001](docs/adr/001-mvvm-architecture.md). The Model and service layers are implemented. The ViewModel and SwiftUI screens are still pending.

* **Model:**
  * `SleepRecord`: Primary `@Model` entity with `id`, `bedTime`, `wakeTime`, `energyLevel`, `note`, `createdAt`, and `sleepLatencyMinutes`. The computed `durationInHours` property subtracts the sleep latency from the total time in bed.
* **Services / Logic Engine:**
  * `SleepCalculator`: Pure math utility for 90-minute cycles. It generates wake-up times and bedtimes for 3 to 7 cycles (including latency) and calculates completed cycles and estimated hours.
  * `SleepMetrics`: Data aggregator for average energy, average sleep duration, average latency, one-day lookup, and a history sorted from newest to oldest.
  * `NotificationManager`: Requests permission, registers the `EVENT_YES_ACTION_CATEGORY` category with the `YES_ACTION` button, schedules a `WAKE_UP_ALARM` with bedtime and latency data, and cancels pending notifications. It also sends the confirmed record back through the `onSleepRecordConfirmed` callback.
* **ViewModel:** Planned. It will bind UI state, call the services, and manage the SwiftData context.
* **View:** Planned. Screens will use SwiftUI and the dark palette (`#1E1E1E` background, `#E9B71A` accent).

Architecture decisions are documented in [docs/adr](docs/adr). C4 diagrams, the UML diagram, and wireframes are in [docs/UML](docs/UML).

## Project Structure

```text
Doze/
├── Doze/                     # App Source Code
│   ├── App/
│   │   └── DozeApp.swift
│   ├── Core/
│   │   ├── Data/
│   │   │   └── SleepRecord.swift
│   │   └── Notifications/
│   │       └── NotificationManager.swift
│   ├── Features/
│   │   ├── SleepTracking/
│   │   │   └── SleepCalculator.swift
│   │   └── Metrics/
│   │       └── SleepMetrics.swift
│   └── Resources/
│       └── Assets.xcassets
├── DozeTests/
│   ├── NotificationManagerTests.swift
│   ├── SleepCalculatorTests.swift
│   ├── SleepMetricsTest.swift
│   └── SleepRecordTests.swift
├── DozeUITests/
│   ├── DozeUITests.swift
│   └── DozeUITestsLaunchTests.swift
├── docs/
│   ├── Roadmap.md
│   ├── adr/
│   │   ├── 001-mvvm-architecture.md
│   │   ├── 002-swiftdata-persistence.md
│   │   ├── 003-offline-first-strategy.md
│   │   ├── 004-user-notifications-alarm.md
│   │   └── adr-template.md
│   └── UML/
│       ├── C4_Context_Doze.png
│       ├── C4_Containers_Doze.png
│       ├── UML_DOZE.png
│       ├── UML_Doze.drawio
│       ├── WireFrimes1.jpeg
│       ├── WireFrimes2.jpeg
│       └── WireFrimes3.jpeg
└── README.md
```
