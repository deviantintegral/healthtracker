---
id: 3
group: "today-ui"
dependencies: [2]
status: "completed"
created: 2026-12-06
skills:
  - swiftui
complexity_score: 6
complexity_notes: "One skill, but SwiftUI List selection plus the shared inspector has known hang pitfalls (#194) on iPad and Mac; kept as one task because the selection tags and the inspector content share one enum and one file pair."
execution_profile: "standard-implementation"
---
# Today: selectable rows and the "where it came from" inspector

## Objective
On the Mac and on iPad in regular width, let each Today row be selected and show in the shared inspector where its number came from (#87). iPhone and compact iPad are unchanged (rows not tappable).

## Skills Required
SwiftUI (`List(selection:)`, `.inspector` via the shared `sectionInspector`), macOS and iPadOS.

## Acceptance Criteria
- [ ] `TodayView` takes `inspectorShown: Binding<Bool>` and applies `sectionInspector(isPresented:)` itself (inside the view, before `.sheet`), like `LogView`. `SectionView`'s `.today` case passes `$inspectorShown` and no longer adds `InspectorEmptyState` itself. Keep `.id(today)` on `TodayView`, so selection (`@State` in `TodayView`) clears when the day rolls over.
- [ ] A `TodayRow: Hashable` selection enum: `.remaining`, `.activeEnergy`, `.goal`, `.food`, `.meal(MealType)`, `.nutrient(Nutrient)`. List rows get `.tag(...)`: Goal, Food, each meal-type row, each nutrient row. The two summary figures (Calories Remaining and Active Energy) share one list row, so where the inspector is available each figure selects its tag on click/tap (`contentShape` + `onTapGesture`, `.accessibilityAddTraits(.isButton)`, identifiers `today-remaining-figure` and `today-active-energy-figure`) and the selected figure gets a visible selected background (accent-tinted rounded rectangle); the row itself has no tag. The figures' inner buttons (Set a Goal, Connect Apple Health) must keep working.
- [ ] Selection exists only where `@Environment(\.inspectorAvailable)` is true: `List(selection: $selection)` there; elsewhere the existing plain list with no selection and no tap handling on figures. Clear selection when `inspectorAvailable` turns false (as `LogView` does). Selection must not break the meal rows' Add Food buttons.
- [ ] Never hand SwiftUI a freshly built `Binding(get:set:)` for selection or the inspector (#194). Use `$selection` from `@State`.
- [ ] Inspector content in a new `HealthTracker/Today/TodayInspector.swift`, built from `InspectorPane`, `InspectorEmptyState(hint:)` (hint: "Select a row to see where its number came from.") and `InspectorNutrientRow`:
  - **Nutrient** (and **Food**, which is `.energy`; and **meal type**, the energy breakdown of that meal type's entries only): title = the nutrient name (or "Food", or the meal type name), summary = the total ("≥ " prefix when incomplete; energy in the user's `EnergyUnit`). Then one `Section` per meal group, header "<Meal type> · <time>" (time with `.formatted(date: .omitted, time: .shortened)`), rows: food name (with brand as secondary text if present, wrapping, never truncated), its amount (`EntryAmount.displayText` from `HealthTracker/Shared/Units.swift`) and its value and share (`share.formatted(.percent.precision(.fractionLength(0)))`; "≥" on an incomplete one). Then a "Not listed by" section with those foods and a footer: "These foods don't list <nutrient>, so the total is at least this much." Empty day: "Nothing logged today." Identifiers: `inspector-contribution-<name>`, `inspector-not-listed`.
  - **Active Energy**: title "Active Energy", summary the value, a row "Source: Apple Health" and "Updated" with `activityUpdatedAt` formatted relative/short date-time. With no data: the existing "No activity data" wording, and on iOS the `ConnectHealthPrompt` (move it so both files can use it, or make it internal). Don't claim the Mac read Health itself: on macOS add a footer "Synced from your iPhone through iCloud." Identifier `inspector-active-energy-source`.
  - **Goal**: title "Goal", summary the goal value or "No goal set"; row "In effect since" with `goalEffectiveFrom` (formatted as a date), and the existing Set a Goal / Settings link (macOS `SettingsLink`; iOS presents Today's `.settings` sheet: pass a closure). Identifier `inspector-goal-since`.
  - **Remaining**: title "Calories Remaining" (or "Calories Over" when over), summary the figure; rows Goal, − Food, + Active Energy (0 / "None" when nil), = Remaining, with values matching `RemainingCalories.compute` (use `summary.remaining`). No goal: say a goal is needed, with Set a Goal. Identifier `inspector-remaining-sum`.
- [ ] Every string is plain and in the app's existing style; numbers use the user's `EnergyUnit` and the nutrient's `format`.
- [ ] Builds warning-free on macOS and iOS (verified by the orchestrator on a Mac VM; you can't build on Linux, so read your code carefully). `cd Packages/HealthCore && swift test` still passes.
- [ ] README.md: one sentence in the app overview: on Mac and iPad the inspector explains a selected Today row.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI only; no UIKit/AppKit. Logic stays in HealthCore (`NutrientBreakdown`, `RemainingCalories`); views only draw. No new menu commands are needed (selection is a list interaction; ⌃⌘I already toggles the inspector). Keep the `TodayView` change to selection and the inspector: plan 30 runs in parallel and extracts a day-summary view from `TodayView`.

## Input Dependencies
Task 2's `DaySummary.entries`, `goalEffectiveFrom`, `activityUpdatedAt`, `breakdown(of:)`.

## Output Artifacts
Selectable Today rows and the Today inspector, with accessibility identifiers for task 4's UI tests: list rows `today-row-goal`, `today-row-food`, `today-nutrient-<Nutrient.rawValue>` (on the nutrient row), existing `today-meal-<Meal>` stays; figures `today-remaining-figure`, `today-active-energy-figure`; inspector identifiers above plus the shared `inspector-title`, `inspector-summary`, `inspector-empty`.

## Implementation Notes
<details>
Read first: `HealthTracker/Today/TodayView.swift`, `HealthTracker/Inspector/SectionInspector.swift` (its header comment is the recipe for adding a section's inspector; and the #194 note on stored bindings), `HealthTracker/Inspector/InspectorPane.swift`, `HealthTracker/Sections/SectionView.swift`, and `HealthTracker/Log/LogView.swift` around `selectableList`, `usesInspector` and `.sectionInspector` for the pattern.

The `summary` is loaded in `body` (`refreshedSummary`). Compute it once in `body` and pass it to the inspector closure; the inspector content is a `TodayInspector(selection:summary:energyUnit:openSettings:)` view.

On macOS a `List` with selection highlights the selected row itself. For the two figures in the summary row, draw the highlight yourself (e.g. `.background(selection == .remaining ? Color.accentColor.opacity(0.15) : .clear, in: .rect(cornerRadius: 8))` with some padding). Selecting a figure sets `selection = .remaining`, which clears any list row selection since it's a single-selection `TodayRow?`.

Use `.accessibilityIdentifier` on rows via the `LabeledContent` so UI tests can click them; nutrient row identifier `today-nutrient-\(nutrient.rawValue)`.

The `TodaySheet.settings` case is iOS-only; the inspector's Set a Goal on iOS sets `sheet = .settings` through a closure passed in.

Don't add sleeps. Don't add a `Binding(get:set:)` anywhere in this change.

Commit with a Conventional Commit message (for example `feat(today): explain a selected row in the inspector`) ending with the trailers:

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01WX2DCVJUt8MCcboQ5vXBwS

Run git commands one at a time.
</details>
