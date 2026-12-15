# ADR-005: Export and Import Nights as CSV Files

* **Status:** Accepted
* **Date:** 2026-12-14
* **Author:** Gadiel Uicab

## 1. Context and Problem Statement
Doze stores every night only on the device (ADR-002, ADR-003). Without an account or a server, a user who changes phones, reinstalls the app or wants to look at their nights in a spreadsheet has no way to take the data out or bring it back. The Settings screen needs an export and an import that keep the app offline and free of external dependencies.

## 2. Considered Options
* **Option A:** JSON backup file (`Codable`)
* **Option B:** CSV file, one row per night
* **Option C:** Copy of the SwiftData SQLite store

## 3. Decision Outcome
* **Decision:** Selected **Option B (CSV)**. The same file is both the export and the backup that Import reads.

## 4. Rationale
CSV opens directly in Numbers, Excel and Google Sheets, so the export is useful to the user and not only to Doze. One format means one action in the UI. It is plain text, so it survives AirDrop, Mail and Files without special handling, and it can be written and parsed with the standard library only.

**File format** (UTF-8, RFC 4180 quoting, `\n` line endings):

```
wake_time,bed_time,latency_min,energy,note
2026-12-14T07:00:00-06:00,2026-12-13T23:15:00-06:00,15,4,"Late dinner, slept fine"
```

* Times are ISO 8601 with the UTC offset, so a night keeps its local time when the file moves between time zones.
* `energy` is 1–5, or empty for a night logged from the alarm and not rated yet (amended by ADR-006). `note` may be empty and may contain commas, quotes (doubled) or line breaks (quoted field).
* The header is required: a file whose first row differs is rejected as "not a Doze export".

**Import rules**
* A night belongs to the day you woke up (same rule as `SleepLogStore`). If that day already has a night, the existing one is kept and the row counts as "already here".
* Invalid rows (unreadable time, energy outside 1–5, waking up before going to bed, more than 16 hours in bed or a latency outside 0–90 min) are skipped and counted; the rest is imported.
* The result is reported to the user: "Imported 30 nights · 12 already here".

**System APIs:** `ShareLink` with a `Transferable` file for export (Files, AirDrop, Mail) and `fileImporter` for import. No third-party code.

## 5. Consequences (Trade-offs)
* **Positive Consequences:**
  * The user owns a readable copy of their data, in line with the privacy promise of ADR-003.
  * No dependencies, no network, no entitlement.
  * The parser and encoder are pure functions and fully unit tested.
* **Negative Consequences (Accepted Risks):**
  * CSV has no schema version. A future column change must stay backward compatible (new columns appended at the end) or bump the header.
  * Import never overwrites: a night edited in another copy of the file is not merged into an existing day.
  * A user can edit the file by hand and break it; such rows are skipped instead of failing the whole import.

## 6. Mitigation Strategies
* The header acts as a format marker; parsing is tolerant of `\r\n`, a trailing empty line and a UTF-8 BOM.
* Round-trip tests (export → import) guard the format.

## 7. References
* RFC 4180 — Common Format and MIME Type for CSV Files.
* Apple Developer Documentation: `ShareLink`, `Transferable`, `fileImporter(isPresented:allowedContentTypes:onCompletion:)`.
