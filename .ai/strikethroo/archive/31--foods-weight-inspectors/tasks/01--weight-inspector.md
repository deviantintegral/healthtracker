---
id: 1
group: "weight-inspector"
dependencies: []
status: "completed"
created: 2026-12-06
skills:
  - swiftui
  - swiftdata
complexity_score: 5
execution_profile: "standard-implementation"
---
# Weight inspector

## Objective
On the Mac and on iPad in regular width, the Weight section's inspector shows the selected weight: an app-origin weight is edited in place (value, time, note) with the shared save rule; a Health-origin weight is shown read-only with its source. Double-click, Return and Edit… open the inspector and focus the value field where it is available; compact width keeps `WeightForm`.

## Skills Required
SwiftUI (inspector, List selection, focus) and SwiftData edits through HealthStore helpers.

## Acceptance Criteria
- [ ] New `HealthTracker/Weight/WeightInspector.swift` with the editor (app-origin) and read-only (Health-origin) states, built from `InspectorPane`.
- [ ] `WeightView` shows `InspectorEmptyState`, `InspectorMultipleSelection` or the weight's inspector for the selection, keyed by the weight's `persistentModelID`.
- [ ] Each commit is one `modelContext.edit(undoManager:)` calling `WeightEntry.update(kilograms:timestamp:note:)`, with undo action name "Change Weight". A value ≤ 0 or empty isn't saved and shows an error.
- [ ] Where `inspectorAvailable`, Edit… / double-click / Return select the weight, set `inspectorShown = true` and focus the value field; elsewhere they open `WeightForm` as now. New Weight Entry keeps `WeightForm` everywhere.
- [ ] On iOS where the inspector is available, the list has no primary action, so a tap selects (as the Log does). The selection is cleared when the inspector becomes unavailable.
- [ ] A UI-test-only launch argument `-seed-health-weight YES` inserts one Health-origin weight through `WeightEntry.upsertFromHealth` (source "Smart Scale").
- [ ] `grep -n "Binding(get" HealthTracker/Weight` prints nothing.
- [ ] `cd Packages/HealthCore && swift test` passes (no HealthCore change expected).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Shared inspector: `HealthTracker/Inspector/SectionInspector.swift` (read its header comment: the save rule, `commitsOnSubmitOrFocusChange`, `focusesOnRequest`, `inspectorAvailable`) and `InspectorPane.swift`.
- Pattern to copy: `HealthTracker/Log/LogInspector.swift` (`MealInspector`: baseline values, commit, 1 s debounce for the date picker, `onChange` of stored values for undo) and how `LogView.swift` wires `pendingFocus`, `inspect(_:)` and the inspector.
- `WeightEntry.update(kilograms:timestamp:note:)` in `Packages/HealthStore/Sources/HealthStore/HealthSyncRecords.swift` (throws for Health-origin weights; bumps the sync version).

## Input Dependencies
None (plan 21's shared inspector is on main).

## Output Artifacts
- `HealthTracker/Weight/WeightInspector.swift`, updated `HealthTracker/Weight/WeightView.swift`.
- `-seed-health-weight` in `HealthTracker/App/UITestSeed+Trends.swift` (or `UITestSeed.swift`).
- Accessibility identifiers for the UI test task: `inspector-weight-value`, `inspector-weight-value-error`, `inspector-weight-time`, `inspector-weight-note`, `inspector-weight-source`, `inspector-weight-readonly` (on the read-only pane's explanation text). The shared `inspector-title`, `inspector-summary`, `inspector-empty`, `inspector-multiple` come from the shared parts.

## Implementation Notes
<details>
<summary>Detailed guidance</summary>

App and UI code cannot be built on Linux. Write carefully, warning-free code (CI fails on any warning). Never hand SwiftUI a freshly built `Binding(get:set:)` as a focused value or inspector binding (issue #194); use `$state` bindings.

**WeightInspector.swift**

```swift
enum WeightInspectorField: Hashable { case value }

struct WeightInspector: View {
    let weight: WeightEntry
    let undoManager: UndoManager?
    @Binding var pendingFocus: WeightInspectorField?
    ...
}
```
- If `weight.origin == .health`: read-only `InspectorPane(title: unit.format(kilograms:), summary: "From <healthSourceName ?? "Apple Health">")` with a Section of `LabeledContent` rows Weight, Time (`.formatted(date: .abbreviated, time: .shortened)`), Note (only if present), and a Section with the sentence. On iOS: "To change or delete this weight, use the Health app." On macOS (no HealthKit; Health data arrives from the iPhone through iCloud): "This weight came from Apple Health on your iPhone. To change or delete it, use the Health app there." Give the summary row nothing extra; give the sentence the identifier `inspector-weight-readonly`, and the source `LabeledContent("Source", ...)` row `inspector-weight-source`. No editable fields.
- Otherwise the editor: state `value: Double?`, `timestamp: Date`, `note: String`, `baseline` (a small Equatable struct of kilograms-in-display-unit value, timestamp, note), `@FocusState focus: Field?` (`.value`, `.note`; the DatePicker can take focus too on Mac but use the debounce like `MealInspector`).
  - `InspectorPane(title: <baseline value formatted with unit>, summary: <baseline timestamp formatted>)`.
  - Section: `LabeledContent("Weight") { HStack { NumberField(title: "Weight", value: $value, maximumFractionDigits: 1).focused($focus, equals: .value).accessibilityIdentifier("inspector-weight-value"); Text(unit.rawValue).foregroundStyle(.secondary) } }`, and when `(value ?? 0) <= 0` a red footnote "Enter a weight above zero." with identifier `inspector-weight-value-error` (check how `AmountFields` shows its error with `showsError` for the style). `DatePicker("Time", selection: $timestamp).accessibilityIdentifier("inspector-weight-time")`, `TextField("Note", text: $note, axis: .vertical).focused($focus, equals: .note).accessibilityIdentifier("inspector-weight-note")`. Make sure each field has an accessibility label (the NumberField's title gives "Weight").
  - `.commitsOnSubmitOrFocusChange(focus, perform: commit)`; `.task(id: timestamp) { 1 s debounce then commit }` exactly as `MealInspector`; `.onChange(of: storedValues) { guard focus == nil; show(values) }` so undo and other windows update the fields; `.focusesOnRequest($pendingFocus, for: .value) { focus = .value }`.
  - `commit()`: guard `!weight.isDeleted, weight.modelContext != nil, weight.origin != .health`, `let value, value > 0`; build the draft (note trimmed, empty → nil); `guard draft != baseline`; `modelContext.edit(undoManager: undoManager) { try? weight.update(kilograms: unit.kilograms(from: value), timestamp: draft.timestamp, note: .some(draft.note)) }`; `undoManager?.setActionName(String(localized: "Change Weight"))`; `baseline = draft`. Compare the stored value in the display unit (round as `WeightForm` displays: `BodyWeightUnit.current.value(fromKilograms:)`) so an untouched field never commits.
  - `@AppStorage(PreferenceKey.bodyWeightUnit) private var unit: BodyWeightUnit = .localeDefault`.

**WeightView.swift**
- Add `@Environment(\.inspectorAvailable) private var usesInspector` and `@State private var pendingFocus: WeightInspectorField?`.
- Replace `.sectionInspector(isPresented: $inspectorShown) { InspectorEmptyState() }` with `{ inspector }` (keep it before `.sheet`, as the comment says).
- `inspector`: selected weights = `weights.filter { selection.contains($0.persistentModelID) }`; count > 1 → `InspectorMultipleSelection(count:)`; one → `WeightInspector(weight:, undoManager: undoManager, pendingFocus: $pendingFocus).id(weight.persistentModelID)`; none → `InspectorEmptyState(hint: "Select a weight to see or change it.")`.
- `edit(_ weight: WeightEntry)`: if `usesInspector` { `selection = [weight.persistentModelID]; inspectorShown = true; pendingFocus = .value` } else { `sheet = .edit(weight)` }. Use it for the context menu's Edit… and the primary action. Health weights stay excluded from Edit… as now (the primary action on a Health weight where the inspector is available may just select it; it must not open any editor).
- Context menu: on macOS keep `primaryAction`. On iOS, when `usesInspector`, apply `.contextMenu(forSelectionType:menu:)` without `primaryAction` (a tap then selects, as the Log on iPad), otherwise keep the existing one with `primaryAction`. Factor the menu into a `@ViewBuilder func menu(_ ids:)` and branch with a small `@ViewBuilder` helper so both branches share it.
- `.onChange(of: usesInspector) { _, available in if !available { selection.removeAll() } }` like `LogView`.
- The selection is a `Set<PersistentIdentifier>`, so a time change that re-sorts the list keeps it.
- Also drop selected IDs that no longer exist when `weights` changes (undo of an insert, sync), like `FoodsView` does for foods.

**Seed**: in `HealthTracker/App/UITestSeed+Trends.swift` add `static let seedHealthWeightArgument = "-seed-health-weight"` and, in `seedTrendsIfRequested` (or a separate function called from the same place as other seeds; check `AppStore`/`HealthTrackerApp` for where `seedTrendsIfRequested` is called), when both `AppStore.uiTestingArgument` and the argument are present: `_ = try? WeightEntry.upsertFromHealth(sampleUUID: UUID(), date: <yesterday 7:30 local>, kilograms: 72.5, sourceName: "Smart Scale", in: context); try? context.save()`. It must work with or without `-seed-trends`. Don't change `DemoData` (Developer > Sample Data uses it).

No HealthCore logic is added, so no new unit test; the UI test task covers behaviour.
</details>
