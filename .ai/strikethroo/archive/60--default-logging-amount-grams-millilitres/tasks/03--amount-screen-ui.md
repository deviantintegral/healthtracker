---
id: 3
group: "app-ui"
dependencies: [1, 2]
status: "completed"
created: 2026-12-09
skills:
  - swiftui
  - swift
complexity_score: 6
complexity_notes: "One shared SwiftUI component, but Add Food, the entry editor, the Log inspector (with its undo and save-on-focus rules) and five recipe editor routes all use it, so every caller changes together."
execution_profile: "demanding"
---
# Rework the shared amount screen to <number> <unit> with presets

## Objective
Make every amount screen show a number field, a g/ml unit picker (adding a serving only when it has no weight or volume) and preset buttons, starting at HealthCore's default. Make the Log inspector save only real changes, and save a preset tap at once.

## Skills Required
SwiftUI for iOS and macOS, and Swift.

## Acceptance Criteria
- [ ] HealthCore's `AmountUnit` replaces `AmountChoice` in `HealthTracker/Log/EntryForm.swift`, or `AmountChoice` is rebuilt on it. `AmountOptions.choices` uses `AmountRules.units`. The picker reads "grams (g)", "millilitres (ml)" and the serving's name.
- [ ] `AmountFields` shows the presets from `AmountRules.presets` as buttons below the amount row, only when there are presets.
  - Labels: "Serving · 30 g", "Package · 500 g" or "<name> · 250 ml", localized and following `docs/ui-text.md`.
  - VoiceOver labels read in words, such as "Serving, 30 grams".
  - Accessibility identifiers: `amount-preset-serving`, `amount-preset-package`, and `amount-preset-<index>` for the others.
  - Tapping one sets the unit and the quantity together.
- [ ] `AmountForm` starts at `initial` converted with `AmountRules.converted`, when that scales, else at `AmountRules.defaultAmount(lastAmount: nil)`. User foods still pass `food.suggestedAmount`. Reference foods, in Add Food and in the recipe editor, now start at the default too.
- [ ] `EntryAmountEditor` and the recipe editor's `.editAmount` open at the stored amount converted to g or ml.
- [ ] In `HealthTracker/Log/LogInspector.swift`:
  - the fields show the stored amount converted to g or ml;
  - `commit()` saves only when `!AmountRules.isSameAmount(shown, entry.amount)`, and the `onChange(of: entry.amount)` re-sync uses the same comparison;
  - a preset tap saves at once, as one "Change Amount" undo step, even when the unit doesn't change. For example, pass an `onPreset` callback from `AmountFields`.
- [ ] In `HealthTracker/Scanning/LabelScanService.swift`, the fallback basis serving ("1 serving") has `kind: .serving`.
- [ ] Every caller of `AmountChoice` still builds: grep `AmountChoice`, `AmountOptions`, `AmountFields` and `AmountForm` in `HealthTracker/`.
- [ ] `scripts/mac-vm/run.sh build` passes with no warnings. Exit 75 means no VM was free: say so, and CI verifies it. This code can't be built on Linux.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- CLAUDE.md rules that apply:
  - Views only draw HealthCore's results.
  - The issue #34 rule (a view whose toolbar presents a sheet reads the presentation state) isn't affected, but keep `choice` and `quantity` as `@State` in the views that own them now.
  - The Mac-assed rule: presets are buttons inside the form, not commands, so they need no menu items.
- Files: `HealthTracker/Log/EntryForm.swift`, `HealthTracker/Log/LogInspector.swift`, `HealthTracker/Foods/RecipeEditor.swift` (the `AmountForm` call sites at about lines 411–470, and `importedAmount(...)` as `initial`), `HealthTracker/Scanning/LabelScanService.swift`, and `HealthTracker/Shared/Units.swift` (`EntryAmount.displayText` stays).
- Format preset numbers the same way `EntryAmount.displayText` does ("30 g", "250 ml").

## Input Dependencies
Tasks 1 and 2 (`ServingSize.kind` and `AmountRules`).

## Output Artifacts
The new amount UI and its accessibility identifiers, used by the UI tests in task 5.

## Implementation Notes
<details>
<summary>Guidance</summary>

- Layout: in the `Form` section, keep the Unit picker and the Amount row. Add a row of `.bordered` buttons for the presets, using an `HStack` or `ViewThatFits` or a wrapping layout, so they fit on iPhone at larger text sizes. A `ScrollView(.horizontal)` row is acceptable. Keep the Energy row last.
- Inspector: today it has `.onChange(of: choice) { commit() }` and commits on submit or focus loss. Add a preset action that sets `(choice, quantity)` and calls `commit()` directly.
- `AmountForm.setInitialValues`: replace the "first choice, quantity 1" fallback with `AmountRules.defaultAmount`.
- Add no tests here: the UI tests are task 5, and this task adds no HealthCore logic. Say so in your report.
- CI fails on any build warning. You can't build on Linux, so use `scripts/mac-vm/run.sh build` (see `docs/mac-vm.md`). Report its exit code and the output of its warnings check honestly. Don't commit: the orchestrator commits each phase.
</details>
