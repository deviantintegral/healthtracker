---
id: 4
group: "review"
dependencies: [1, 2]
status: "completed"
created: 2026-12-06
skills:
  - ux-writing
  - swift
complexity_score: 6
complexity_notes: "Wide (app, HealthIntents, HealthCore, plists) but copy-only; HealthCore tests pin some wording and run on Linux."
execution_profile: "docs-and-config"
---
# Review and apply text changes: settings, trends, menus, Siri and HealthCore text

## Objective
Give every inventory row in the areas **Trends, Weight, Settings, Backup, Reminders, Menus and App, Watch, Siri and Shortcuts, HealthCore display text, Permissions** a verdict against `docs/ui-text.md`, apply the changes, and update every test that matches the old wording.

## Skills Required
ux-writing (apply written rules), swift (HealthCore, HealthIntents, App Intents display text).

## Acceptance Criteria
- [ ] Every row in those sections of `ui-text-inventory.md` has Verdict `keep`, `change` (with New text and the rule number) or `drop` (not copy). No empty verdicts in those sections.
- [ ] Changes applied only in `HealthTracker/{App,Sections,Shared,Trends,Weight,Settings,Health,Backup,Reminders,Watch,Siri}/`, `HealthTrackerWatch/`, `Packages/HealthIntents/Sources`, `Packages/HealthCore/Sources` (display text only), `project.yml` (`NSCameraUsageDescription` value only) and `HealthTracker/Info.plist` (usage description values only). Words only: no raw value, enum case, `UserDefaults` key, backup field/CSV header, accessibility identifier, or App Shortcut **invocation phrase** change (rule: phrases stay unless one is wrong; if you change one, call it out under "Cross-area" in the inventory).
- [ ] Siri answers and spoken dialogs read naturally aloud (rule 13); `SiriAnswersTests`, `LabelCheckTests` and any other test asserting text are updated to the new wording.
- [ ] For every changed string, tests in `HealthTrackerUITests`, `HealthTrackerTests` and `Packages/*/Tests` were grepped and updated (prefer an accessibility identifier where a UI test matched visible text).
- [ ] Problems that need a UI change are listed under "Issues to file" at the bottom of the inventory.
- [ ] Verification: `cd Packages/HealthCore && swift test 2>&1 | tail -5` reports all tests passed (exit 0). `grep -rn '\.\.\."' HealthTracker/{App,Trends,Weight,Settings,Health,Backup,Reminders,Watch,Siri} HealthTrackerWatch Packages/HealthIntents/Sources Packages/HealthCore/Sources | grep -v '\.\.\."[a-zA-Z0-9]'` prints no UI text.

## Technical Requirements
HealthCore is Foundation-only and builds on Linux: run `swift test` there (it takes a few minutes; `swift build` first if needed). HealthIntents and the app can't build on Linux: keep edits to literal text. `LocalizedStringResource`/`IntentDialog`/`DisplayRepresentation` literals change only their text. Backup CSV headers in `BackupCSV` and anything in `docs/backup-format.md` are data, not copy: never change them.

## Input Dependencies
Task 1: `docs/ui-text.md`. Task 2: `ui-text-inventory.md`.

## Output Artifacts
Edited sources and tests in the listed areas; verdicts in the inventory's sections; "Issues to file" list.

## Implementation Notes
<details>
- Task 3 edits the other sections of the same inventory file at the same time. Edit the inventory **only with the Edit tool** on rows in your own sections (never Write the whole file); re-read before retrying a failed edit.
- Read `docs/ui-text.md` and the plan's "Plan Clarifications" first. Be conservative: change a string only when it breaks a numbered rule.
- Calories/Energy (User decision): "Calories" for the day's budget and totals (Siri's "Calories Left", Trends' Calories card); "Energy" for the nutrient row/unit picker; "Active Energy" stays.
- Siri: App Shortcut phrases in `HealthTracker/Siri/HealthShortcuts.swift` stay. Titles, `shortTitle`, parameter prompts, dialogs, entity type names, `AppEnums` case display names and `SiriAnswers` are reviewed. Spoken text: no symbols or abbreviations a voice would stumble on (e.g. "kcal" → "calories" in spoken sentences, unless the formatter produces it).
- Nutrient display names (`Nutrient.swift`): change only the display name mapping, never the `rawValue` (stored as JSON keys).
- Reminders (`HealthCore/Reminders`): notification text is UI; identifiers and keys are not.
- Menu commands in `HealthTracker/App/` (e.g. `*Commands.swift`): macOS UI tests find menu items by title. Grep `HealthTrackerUITests` for each title you change and update it.
- Settings footers: rule 7 (one or two sentences: what happens, what to do); platform words only in `#if os(...)` branches (rule 10).
- Permission strings: say why the app needs access in one sentence, naming what it reads or writes.
- If task 3 left notes under "Cross-area" about a button whose menu command you own, keep the menu title in step.
- Do not commit; the orchestrator commits per phase.
</details>
