---
id: 4
group: "watch-app"
dependencies: [2]
status: "completed"
created: 2026-12-09
skills:
  - watchconnectivity
  - swiftui
complexity_score: 5
execution_profile: "demanding"
---
# Watch app: background snapshots for the complication, and open Today

## Objective
Make the watch app receive snapshots in the background (session activated at launch, the WatchConnectivity background task handled, `didReceiveUserInfo` snapshots handled like the application context), save each accepted snapshot to the App Group file, reload the complication timelines, and select the Today page when opened from the complication's URL.

## Skills Required
WatchConnectivity and SwiftUI app lifecycle on watchOS.

## Acceptance Criteria
- [ ] `WatchSession.start()` runs at app launch, not only in the window's `.task`; calling it twice stays a no-op.
- [ ] The app handles `.backgroundTask(.watchConnectivity)`: it makes sure the session is started and waits (bounded) until `WCSession.default.hasContentPending` is false and received data is saved before returning.
- [ ] `Delegate` implements `session(_:didReceiveUserInfo:)`: a `WatchMessageKey.snapshot` entry goes to `didReceiveSnapshot` exactly like the application context.
- [ ] `receive(snapshotData:)`, after accepting a snapshot, also writes it with `WatchSnapshotFile.save` and calls `WidgetCenter.shared.reloadAllTimelines()`. Older snapshots (by `createdAt`) are still ignored. The app still opens with the last snapshot.
- [ ] `onOpenURL` with `WatchSnapshotFile.todayURL` selects the Today page: the `TabView` gains a `selection` binding with tags for Today, Log and Weight.
- [ ] If the URL scheme must be registered for `widgetURL` to reach `onOpenURL`, add `CFBundleURLTypes` to the watch app's Info.plist (from task 2).
- [ ] No warnings; `scripts/mac-vm/run.sh build` passes (exit 75: record and move on).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Files: `HealthTrackerWatch/HealthTrackerWatchApp.swift`, `HealthTrackerWatch/WatchSession.swift`.
- WatchConnectivity delegate callbacks arrive off the main actor; keep the existing pattern (only `Data` crosses to the main actor; `@Sendable` closures).
- `WatchMessageKey.snapshot` is the key the iPhone uses for both the application context and (task 5) complication user info.

## Input Dependencies
Task 2 (App Group, `WatchSnapshotFile`, URL constant).

## Output Artifacts
A watch app that keeps the App Group file current and the complication fresh, also when woken in the background.

## Implementation Notes
<details>
- Background task sketch on the `App`'s scene:

```swift
.backgroundTask(.watchConnectivity) {
    await session.receivePendingContent()   // start(), then wait for pending content
}
```
  where the wait polls `WCSession.default.hasContentPending` with short `Task.sleep`s, bounded (about 10 s). Explain the choice in a comment.
- `@State` isn't readable in `App.init`. Options: hold the session in a `WKApplicationDelegateAdaptor` and start it in `applicationDidFinishLaunching`, or create it in `init` and store it in `@State(initialValue:)` after calling `start()`. Keep `WatchSession` `@MainActor`.
- Page selection: `enum WatchPage: Hashable { case today, log, weight }`, `@State private var page = WatchPage.today`, `TabView(selection: $page)` with `.tag(...)`.
</details>
