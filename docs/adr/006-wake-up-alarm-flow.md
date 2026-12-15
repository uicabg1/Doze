# ADR-006: Wake-up Alarm Flow and Unrated Nights

* **Status:** Accepted
* **Date:** 2026-12-14
* **Author:** Gadiel Uicab

## 1. Context and Problem Statement
ADR-004 chose local notifications for the alarm, and the MVP promises a wake-up notification whose confirmation button logs the night. Three questions were still open:

* How the alarm makes up for a notification that only plays a short sound (ADR-004 accepted that risk).
* What the confirmation saves, given that a `SleepRecord` always had an energy rating from 1 to 5, and the user hasn't rated anything yet when they confirm.
* How many alarms exist when both Wake-up and Bedtime can set one.

## 2. Considered Options
**What "I'm up" saves:**
* **Option A:** A night with a default energy of 3 (what the first `NotificationManager` did).
* **Option B:** A night marked as not rated yet (`energyLevel = 0`), rated later in Energy.
* **Option C:** Nothing; only remember the wake-up time until the user rates the night.

**How the stored rating is marked as missing:**
* **Option D:** Make `energyLevel` optional (`Int?`), which requires a SwiftData schema migration.
* **Option E:** Keep `Int` and reserve `0`, a value never used by the 1–5 scale.

## 3. Decision Outcome
* **Decision:** Selected **Option B with Option E**. One alarm at a time, which rings at the wake-up time and again 5 and 10 minutes later.

## 4. Rationale
* **Option A** would invent data the user never gave and would move their energy average. **Option C** would lose the night whenever the user forgets to rate it, which breaks the MVP promise.
* Reserving `0` keeps the existing store compatible: no migration and no change to `SleepRecord`. `EnergyLevel(rawValue: 0)` is already `nil`, so Logs, `NightRow`, Edit night and Energy already show an unrated night correctly.
* **Repeats:** because a notification can't loop its sound like a clock alarm, two repeats are scheduled 5 and 10 minutes after the wake-up time. "I'm up" cancels the repeats that haven't rung yet.
* **One alarm:** the alarm identifiers are fixed (`WAKE_UP_ALARM`, `_2`, `_3`, `BEDTIME_REMINDER`), so setting a new alarm replaces the previous one. `AlarmState` remembers the current alarm in UserDefaults, and both screens read it.

**Flow**
1. The bell on Wake-up or Bedtime calls `AlarmState.set(_:)`. On the first tap, this asks for notification permission.
2. `NotificationManager` schedules the alarm and its repeats at the minute shown. On Bedtime, it also schedules a reminder at the bedtime, if that time is still ahead.
3. "I'm up", or tapping one of the alarms, confirms the wake-up:
   - `SleepLogStore.saveWakeUp` creates today's night unrated. If today already has a night, it updates that night's times and keeps its rating and note.
   - The app opens Energy so the user can rate the night.
4. The alarm is forgotten once you confirm, cancel it, or its last repeat has rung.

**Where an unrated night (`0`) is handled**
* Averages (`SleepMetrics`, Logs) skip it.
* Energy shows "Save" until the night has a rating.
* The CSV export writes an empty `energy` field, and import reads an empty field back as unrated. This amends ADR-005, where `energy` was always 1–5; any other value is still an invalid row.

## 5. Consequences (Trade-offs)
* **Positive Consequences:**
  * The night is logged even if the user never rates it.
  * No schema migration.
  * Each piece is unit tested against a fake notification center. These tests no longer wait for the permission dialog.
* **Negative Consequences (Accepted Risks):**
  * `0` is a convention: new code that reads `energyLevel` must treat it as "not rated" (`EnergyLevel.unrated`).
  * The alarm still depends on notification permission and on the ringer, which notifications can't override.
  * Only one alarm exists: an alarm set on Bedtime is replaced by one set on Wake-up.

## 6. Mitigation Strategies
* Permission is asked in context, on the first tap of the bell. If it is denied, the screen says "Notifications are off · Open Settings" and opens the app's notification settings.
* `EnergyLevel.unrated` names the convention, and `UnratedNightTests` covers every place that reads energy.

## 7. References
* ADR-004 (local notifications), ADR-005 (CSV format).
* Apple Developer Documentation: `UNUserNotificationCenter`, `UNNotificationCategory`, `UNCalendarNotificationTrigger`, `UNUserNotificationCenterDelegate`.
