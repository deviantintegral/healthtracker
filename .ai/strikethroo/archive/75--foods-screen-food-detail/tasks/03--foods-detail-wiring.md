---
id: 3
group: "foods-list"
dependencies: [1, 2, 4]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 6
complexity_notes: "One file (FoodsView) but several behaviours: push on compact, inspector on iPad, a new sheet case, context menu and a Mac menu command. Kept together because they all change openItem/FoodSheet and splitting would make two tasks edit the same lines."
execution_profile: "standard-implementation"
---
# Foods: tap opens the detail, Log… everywhere

## Objective
Wire the shared detail and the Log… sheet into Foods (plan 75, "Foods list: tap, push and Log…"): push the detail on iPhone, show the inspector on an iPad tap, add `FoodSheet.log`, Log… in the context menu, and Food > Log… (⌘L) on the Mac.

## Skills Required
SwiftUI navigation, sheets, focused values and `Commands`.

## Acceptance Criteria
- [ ] Where `inspectorAvailable` is false, `openItem` on a food or recipe pushes the compact detail (`@State` food plus `.navigationDestination(item:)`) instead of `sheet = .edit`. Scans and reference foods unchanged. Mac double-click/Return still open the editor.
- [ ] On iOS with the inspector available and not editing, selecting exactly one food sets `inspectorShown = true`.
- [ ] `FoodSheet` gains `.log(Food)` (id distinct from the edit cases, listed in `foods`), presenting `LogFoodSheet(food:undoManager:)`. The detail's and inspector's Edit set `sheet = .edit(food)`, and Log… sets `sheet = .log(food)`, all from `FoodsView`'s single sheet modifier.
- [ ] The pushed detail pops when its food is deleted or merged away (the existing `onChange(of: foods.map(\.persistentModelID))`), and when `usesInspector` turns true (the existing `onChange(of: usesInspector)`), selecting the food in that case.
- [ ] Context menu: Log… after Edit… for exactly one food (not references, not scans).
- [ ] A new focused scene value (for example `\.logFood`) is set while exactly one food is selected and `sheet == nil`; `FoodCommands` (`HealthTracker/Log/QuickLogCommands.swift`) adds "Log…" after Log Meal Again Today with ⌘L, disabled otherwise. On the Mac VM, confirm ⌘L reaches the item (not a system service); if it clashes, use ⌃⌘L and say why in the comment.
- [ ] `.observes(sheet == nil)` stays; the list keeps its one `.contextMenu(forSelectionType:primaryAction:)` modifier.
- [ ] `scripts/mac-vm/run.sh build` passes with no warnings (exit 75: note it and rely on CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Foods/FoodsView.swift`, `HealthTracker/Log/QuickLogCommands.swift`, and wherever focused values are declared (grep `@Entry var reviewScan`). Warning-free.

## Input Dependencies
Task 1 (detail with `onEdit`/`onLog`, compact wrapper), task 2 (`LogFoodSheet`), task 4 (it edits `FoodsView.swift` first, so the two never edit it at once).

## Output Artifacts
Detail-first Foods on all platforms; Food > Log…. Tasks 6 and 7 test it; task 8 documents it.

## Implementation Notes
<details>
- Read `FoodsView.swift` lines ~154-460 (list, sheet, onChange handlers) and ~585-646 (`openItem`, `showDetails`, `usesPrimaryAction`, `inspector`).
- Foods sits in a `NavigationStack` per tab on iOS (`RootView.content`), so `.navigationDestination(item:)` on the list works. Only attach it under `#if os(iOS)`.
- If presenting the root's sheet while the detail is pushed misbehaves on iOS, give the pushed screen its own single sheet modifier on iOS only, and record why in a comment (plan risk section).
- iPad tap: in the existing `.onChange(of: selection)` (iOS), when `usesInspector && !editMode.isEditing && items.count == 1` and the item is a food, set `inspectorShown = true`.
- The focused value follows `MergeFoodsAction`'s shape (a small struct with a closure). Add the shortcut only while enabled if a disabled item would swallow ⌘L elsewhere (see the comment on `LogPasteboardCommands`).
</details>
