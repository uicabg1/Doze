# ADR-008: Declare UserDefaults and No Data Collection in a Privacy Manifest

* **Status:** Accepted
* **Date:** 2026-12-14
* **Author:** Gadiel Uicab

## 1. Context and Problem Statement
Since May 1, 2024, App Store Connect rejects builds that call a "required reason API" without declaring it, with an approved reason, in a `PrivacyInfo.xcprivacy` file. Doze had no privacy manifest. It calls `UserDefaults` to remember the user's preferences (`SleepPreferences`, `AlarmState`, `BedTimeViewModel`, `EnergyLogViewModel`, `EditNightViewModel`) and, in DEBUG builds, to read launch arguments for screenshots.

The other required-reason categories (file timestamps, system boot time, disk space, active keyboards) are not used, and the app has no third-party SDKs (ADR-003).

## 2. Considered Options
* **Option A:** Declare `NSPrivacyAccessedAPICategoryUserDefaults` with reason **CA92.1**: the app reads and writes information only the app itself can access.
* **Option B:** Declare reason **1C8F.1**, which covers defaults shared through an App Group.

## 3. Decision Outcome
* **Decision:** Selected **Option A**. `Doze/PrivacyInfo.xcprivacy` sits at the root of the app target (the synchronized folder adds it to the app bundle only) and declares:
    * `NSPrivacyTracking` = `false`, with no tracking domains.
    * `NSPrivacyCollectedDataTypes` = empty.
    * `NSPrivacyAccessedAPITypes` = `UserDefaults` with `CA92.1`.

## 4. Rationale
* Every call uses `UserDefaults.standard`. None uses a `suiteName` or an App Group, so CA92.1 is the reason that matches.
* Apple counts data as "collected" only when it leaves the device so the developer or a partner can access it. Doze is fully offline (ADR-003). The CSV export (ADR-005) happens only when the user starts it through the share sheet, so the app collects no data and does no tracking.

## 5. Consequences (Trade-offs)
* **Positive Consequences:**
    * Builds pass the App Store Connect required-reason check.
    * The manifest matches the "Data Not Collected" answer in App Store Connect's App Privacy section.
* **Negative Consequences (Accepted Risks):**
    * The manifest is maintained by hand. Nothing in the build warns when new code starts using another required-reason API.

## 6. Mitigation Strategies
Update `PrivacyInfo.xcprivacy` whenever the app:
* starts using another required-reason API (file timestamps, `systemUptime`/`mach_absolute_time`, disk space, active keyboards);
* shares defaults through an App Group (for example, a widget), which adds reason `1C8F.1`;
* adds a third-party SDK, which must ship its own manifest;
* begins sending any data off the device.

Before each release, generate the privacy report in Xcode (Organizer › Generate Privacy Report) and check it.

## 7. References
* [Privacy manifest files](https://developer.apple.com/documentation/bundleresources/privacy-manifest-files)
* [Describing use of required reason API](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api)
