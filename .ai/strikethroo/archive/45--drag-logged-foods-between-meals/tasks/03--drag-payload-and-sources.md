---
id: 3
group: "app-drag"
dependencies: []
status: "completed"
created: 2026-12-09
skills:
  - swiftui
  - uniform-type-identifiers
complexity_score: 5
execution_profile: "standard-implementation"
---
# Drag payload and draggable food rows

## Objective
Make logged food rows in the Log draggable, carrying an in-app payload of entry identifiers: a single row on iPhone and compact iPad, the whole selection (foods only) where rows are selectable (iPad regular width, Mac).

## Skills Required
SwiftUI drag and drop (`Transferable`, `draggable`, selection drag) and Uniform Type Identifiers.

## Acceptance Criteria
- [ ] New `HealthTracker/Log/LogEntryDrag.swift`: a `Transferable`, `Codable` `LogEntryDrag` holding one entry's `PersistentIdentifier`, with a `CodableRepresentation(contentType: .logEntry)`; `UTType.logEntry = UTType(exportedAs: "ca.furrypaws.healthtracker.log-entry")`.
- [ ] `HealthTracker/Info.plist` declares `ca.furrypaws.healthtracker.log-entry` (conforms to `public.data`, description "HealthTracker Logged Food") in `UTExportedTypeDeclarations`, next to the backup type, keeping the file preprocessor-safe (CLAUDE.md rule).
- [ ] In `MealSection.entryRow` (`HealthTracker/Log/LogView.swift`): the non-selectable button row gets `.draggable(LogEntryDrag(...))` with a preview showing the food's name; the context menu still opens on long-press.
- [ ] Selectable rows use SwiftUI's native selection drag (`.draggable(containerItemID:)` on entry rows and `.dragContainer(for:selection:)` on `selectableList`, or whatever the iOS/macOS 27 SDK names them), so dragging a selected row drags every selected food and an unselected row drags only itself; meal headers are not draggable. No UIKit/AppKit.
- [ ] `scripts/mac-vm/run.sh build` passes with no warnings (exit 75 = no VM; record as unverified and continue).

## Technical Requirements
`PersistentIdentifier` is `Codable`. iOS 27 / macOS 27 SDK. CI fails on any warning.

## Input Dependencies
None.

## Output Artifacts
`LogEntryDrag` and `UTType.logEntry` (used by task 4's drop destinations); draggable rows.

## Implementation Notes
<details>
- Check the exact selection-drag API on the VM before writing much code, e.g. `scripts/mac-vm/run.sh sh 'grep -rn "dragContainer\|containerItemID" "$(xcrun --sdk iphoneos --show-sdk-path)/System/Library/Frameworks/SwiftUI.framework/Modules/" | head -40'` (and the macosx SDK). Use the signatures found; pick the one that resolves `LogSelection` items to `LogEntryDrag` payloads, returning payloads only for `.entry` items (headers yield none).
- `LogSelection` is the List's selection type (`.meal(...)`, `.entry(PersistentIdentifier)`); see `DayMealsList.selectableList`.
- If the drag preview needs a view, use a compact label with the food name, not the whole row.
- Don't add drop destinations here (task 4).
- Keep accessibility identifiers unchanged (`entry-row-<name>`).
</details>
