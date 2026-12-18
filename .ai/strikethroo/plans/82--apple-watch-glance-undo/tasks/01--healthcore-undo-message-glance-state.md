---
id: 1
group: "healthcore-watch"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swift
  - swift-testing
complexity_score: 5
execution_profile: "standard-implementation"
---
# HealthCore: undo request, ledger entry map and glance state

## Objective
Add the watch undo to HealthCore's `Watch/` message format, teach `WatchRequestLedger` which entries each food request created, and add the rule that names Today's state, all tested on Linux.

## Skills Required
Swift (Codable, Foundation only) and Swift Testing.

## Acceptance Criteria
- [ ] `WatchLogRequest.Payload` has `undoFood(requestID: UUID)`; `validationFailure` is `nil` for it; `currentFormatVersion` stays 1; it round-trips through `encoded()`/`decode(_:)`.
- [ ] `WatchLogFailure` has a new case for an undo the iPhone can't match, with the message "Couldn't undo this. Delete it on your iPhone."
- [ ] A function returns what the watch shows for a failure, given whether the request was an undo: any failure of an undo gives the undo message; other requests keep `message`.
- [ ] `WatchRequestLedger` keeps a capped map (same capacity as `ids`) from a food request ID to its entries' `syncID`s, records it, and answers an undo lookup: entries to delete, nothing to delete (recorded as failed, or logged with no entries), or unknown. A ledger JSON saved before this change (no map) decodes with its `ids` and `outcomes` intact.
- [ ] A rule names Today's state from an optional snapshot, a date and a time zone: no snapshot, waiting for today (earlier day, via `isStale`), or current.
- [ ] `cd Packages/HealthCore && swift test` passes, including new tests for all of the above.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthCore/Sources/HealthCore/Watch/WatchLogRequest.swift`, `WatchSnapshot.swift` (or a small new file in `Watch/` for the state rule), `Packages/HealthCore/Tests/HealthCoreTests/WatchMessageTests.swift`. No Apple-only imports.

## Input Dependencies
None.

## Output Artifacts
The undo payload, failure case and message rule, the ledger's entry map and lookup, and the glance state rule, used by tasks 2–5.

## Implementation Notes
<details>
- Read plan 82's Plan Clarifications first; the undo rules there are the contract.
- Ledger: add e.g. `loggedEntries: [LoggedEntries]` (an array of `{requestID, syncIDs: [UUID]}` keeps order for capping) with a custom `init(from:)` using `decodeIfPresent(...) ?? []`. Keep `record(_:failure:)` working; add a way to record entries for a logged request (or an optional `entries:` parameter). Cap by dropping the oldest.
- Lookup semantics: if the ID is in `loggedEntries` with non-empty syncIDs → entries to delete; if it's in `ids` with no entries, or `outcomes` has it with a failure → nothing to delete; otherwise unknown. The iPhone decides "entries all gone" itself, after the fetch (task 2), so the lookup only returns IDs.
- State rule: a small enum (e.g. `WatchGlanceState`: `.noSnapshot`, `.waitingForToday`, `.current`) with a static or init taking `WatchSnapshot?`, `now`, `timeZone`. Keep UI strings out of it unless they're easier tested here; the plan's strings are "Waiting for Your iPhone" / "Open HealthTracker on your iPhone to send your calories and foods to your watch." and "Waiting for Today's Calories" / "Open HealthTracker on your iPhone to update them. You can still log food and weight." — putting them on the enum is fine and lets Linux tests pin them.
- Test philosophy: write a few tests, mostly integration. Test custom logic, edge cases and error conditions (old ledger decoding, capping, each lookup result, the undo message for `notSaved` and `unsupportedVersion`, stale vs current day across midnight). Don't test Codable or framework behaviour for its own sake; combine related scenarios.
</details>
