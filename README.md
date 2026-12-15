# **Doze**

Doze is a native iOS app that helps you plan your sleep around 90-minute sleep cycles and keep a simple daily sleep log. It works completely offline.

## Minimum Viable Product (Version 1.0)

The first version is limited to the following features:

**Core Features (Must Have):**
* **Wake-up Time Calculation:** "If I go to sleep right now, at what time should I wake up to complete n cycles?" The app shows options from 3 to 7 cycles and includes the time needed to fall asleep.
* **Bedtime Reverse Calculation:** "If I want to wake up at 7:00 AM, at what time should I go to sleep?"
* **Wake-up Notification Trigger:** A bell on the Wake-up and Bedtime screens schedules a local notification at the target wake-up time, which rings again 5 and 10 minutes later. On Bedtime, it also schedules a reminder to go to bed. The notification's "I'm up" button logs the night without a rating and opens Energy, where you rate it.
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

The project follows the **MVVM (Model-View-ViewModel)** pattern, as recorded in [ADR-001](docs/adr/001-mvvm-architecture.md). The Model, services, ViewModels and the five SwiftUI screens (Wake-up, Bedtime, Logs, Energy and Settings) are implemented.

* **Model:**
  * `SleepRecord`: Primary `@Model` entity with `id`, `bedTime`, `wakeTime`, `energyLevel`, `note`, `createdAt`, and `sleepLatencyMinutes`. The computed `durationInHours` property subtracts the sleep latency from the total time in bed. An `energyLevel` of `0` marks a night logged from the alarm and not rated yet ([ADR-006](docs/adr/006-wake-up-alarm-flow.md)).
* **Services / Logic Engine:**
  * `SleepCalculator`: Pure math utility for 90-minute cycles. It generates wake-up times and bedtimes for 3 to 7 cycles (including latency) and calculates completed cycles and estimated hours.
  * `SleepMetrics`: Data aggregator for average energy, average sleep duration, average latency, one-day lookup, and a history sorted from newest to oldest.
  * `NotificationManager`: Asks for permission, registers the wake-up category with its "I'm up" button, and schedules the alarm, its two repeats, and the optional bedtime reminder, replacing any previous alarm. It turns "I'm up" into the night to log. It works against a `NotificationScheduling` protocol, so tests use a fake notification center.
  * `AlarmState`: The single alarm shared by Wake-up and Bedtime. It remembers the alarm until the alarm rings out, is cancelled, or is confirmed, and logs the confirmed night through `SleepLogStore.saveWakeUp`.
* **ViewModel:** `@Observable` classes per screen (`WakeUpViewModel`, `BedTimeViewModel`, `EnergyLogViewModel`, `LogsViewModel`, `SettingsViewModel`, `AlarmControlModel`) bind UI state, call the services, and use the SwiftData context through `SleepLogStore`.
* **View:** SwiftUI screens in a warm dark palette with a single gold accent (`#E9B71A`).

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
