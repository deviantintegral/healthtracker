---
id: 4
group: "watch-ui"
dependencies: [1]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - watchconnectivity
complexity_score: 5
execution_profile: "standard-implementation"
---
# Watch: Undo on the Log page

## Objective
Show Undo under the last food logged from the watch and send the undo request to the iPhone.

## Skills Required
SwiftUI on watchOS and WatchConnectivity.

## Acceptance Criteria
- [ ] `WatchSession` keeps the last food request's ID with `lastLoggedFood` and has `undoLastFood()`, which sends `undoFood(requestID:)` under the food's `states` key: by message when reachable, queued otherwise, and always queued while the log's own state is `.queued`.
- [ ] `FoodLogPage` shows an "Undo" button under the last food only while its state is Logged or queued, it hasn't been undone, and the snapshot's day is today (`isStale` false). Its VoiceOver label names the food (for example "Undo Logging Apple"), with accessibility identifier `watch-undo-food`.
- [ ] After an undo, `LogStateLabel` shows "Deleted" on success and the undo failure message (task 1's rule) on any failure, never "Couldn't log this". Logging another food replaces the last food and its Undo.
- [ ] The watch inserts, deletes and stores nothing itself; `HealthTrackerWatch/` still imports HealthCore only.
- [ ] `scripts/mac-vm/run.sh build` passes with no warnings (or exits 75; then CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTrackerWatch/WatchSession.swift`, `FoodLogPage.swift`, `HealthTrackerWatchApp.swift` (`LogStateLabel`). Follow `docs/ui-text.md`.

## Input Dependencies
Task 1.

## Output Artifacts
The watch's Undo UI.

## Implementation Notes
<details>
- Track whether the current `states[food.id]` belongs to the log or the undo (e.g. a `lastFoodUndone`/`undoRequestID` property), so the label picks "Logged" vs "Deleted" and the right failure wording. `LogStateLabel` already takes `successText`; add a way to pass the failure text mapping, or map `.failed` messages in `WatchSession` using task 1's function when it sets the state.
- Queued outcomes arrive through the snapshot's `requestOutcomes` keyed by `queuedRequests[key]`; the undo's ID replacing the log's there is fine (the undo's outcome supersedes).
- No watch UI tests (CLAUDE.md). Screenshots are taken in the plan's Self Validation with a temporary, uncommitted patch.
</details>
