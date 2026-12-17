---
id: 4
group: "add-food"
dependencies: [2, 3]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - swiftdata
complexity_score: 6
complexity_notes: "One view, but it combines the stay-open flow, the banner, Done, the failure alert, the remembered meal and the quick-log button; they share one logging function and one banner, so splitting would make two tasks edit the same code at once."
execution_profile: "demanding"
---
# Add Food stays open after a log, with one-tap logging and row detail lines

## Objective
In `EntryForm`: after a log, return to the list with the "Logged <name>" Undo banner, turn Cancel into Done, keep later logs in the meal the first log created, show an alert when a log fails, add the quick-log button to Recent and Favourites rows, and give every own-food row its amount and energy. Plan 70, findings A1, A2, A13 and A20.

## Skills Required
SwiftUI navigation and sheets; SwiftData through HealthStore helpers.

## Acceptance Criteria
- [ ] Amount-screen Save logs through task 2's helper inside `modelContext.edit(undoManager:)` with action name "Log Food", pops back to the list, clears the search, and shows the shared banner (task 3) "Logged <food name>" with Undo (`add-food-logged`, `add-food-undo`, `add-food-dismiss`) and a VoiceOver announcement. The sheet stays open.
- [ ] The leading toolbar button reads "Cancel" until something is logged in this sheet, then "Done"; both are `.cancellationAction` and close the sheet.
- [ ] `onLogged` is called once, on the first successful log.
- [ ] The sheet remembers the meal its first log created and logs later foods into it while it's live; after Undo deleted it, the next log inserts the empty meal again. A `.slot` empty meal still checks `savedMeal(in:)` first.
- [ ] A failed log stays on the current screen (amount screen or list) with an alert titled "Couldn’t Log This Food", message "Try again.", button OK.
- [ ] Recent and Favourites rows show an icon-only `plus.circle` quick-log button before the star (identifier `entry-quick-log-<food name>`, VoiceOver label "Log <amount display text> of <food name>", at least 44 pt hit area) when the row has an amount that scales; tapping it logs that amount at once with the same banner. Tapping the row still opens the amount screen.
- [ ] Every own-food row (Favourites, Recent, the unsearched food list, own matches in a search) shows "Recipe · Brand · amount · energy", leaving out what's unknown, for the amount it would log: Recent rows from `AmountPrefill.initialAmount(lastAmount: recent.lastAmount, …)`, others from `Food.suggestedAmount`.
- [ ] Reference foods still go through `ReferenceFoodStore.food(for:in:)` in the same edit.
- [ ] `scripts/mac-vm/run.sh build` reports no warnings.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Pass the presenting window's `undoManager` (already an init parameter) to both the edits and the banner.
- Never set `ModelContext.undoManager`.
- Text per `docs/ui-text.md` ("Log", "Logged"; "Add Food" stays the title).
- Don't touch `AmountFields`/`AmountForm` fields (plan 68's scope); only what happens after `onSave`. If the amount screen needs a way to show the alert, add it to `EntryForm`'s presentation of `AmountForm`, not to `AmountFields`.

## Input Dependencies
Task 2 (logging helper) and task 3 (shared banner and undo guard).

## Output Artifacts
The stay-open Add Food flow, quick-log buttons and detail lines, which tasks 5–7 build on and test.

## Implementation Notes
<details>
File: `HealthTracker/Log/EntryForm.swift`. Today `log(amount:food:)` does the write, calls `onLogged()` and always `dismiss()`. Replace with: call the helper in `modelContext.edit(undoManager:)`, `undoManager?.setActionName(String(localized: "Log Food"))`; on success set `chosenFood = nil`, `chosenReference = nil`, `searchText = ""`, `hasLogged = true`, remember the returned meal in `@State`, call `onLogged()` if this was the first log, then set the banner state on the next update (avoid animating the pop and the banner in the same transaction); on failure set an alert flag.

The banner sits in an `.overlay(alignment: .bottom)` on the list inside the `NavigationStack`, like `LogView`. A new log replaces the banner.

Detail line: extend the existing `detail(_:lastAmount:)`; compute the amount once per row and reuse it for the quick-log button so the text always matches what's logged. Use `ServingScaler.factor` for energy as today.

Plan 68 may have landed and changed `AmountForm`'s init or `EntryAmount.displayText`; adapt to whatever is on `main`.
</details>
