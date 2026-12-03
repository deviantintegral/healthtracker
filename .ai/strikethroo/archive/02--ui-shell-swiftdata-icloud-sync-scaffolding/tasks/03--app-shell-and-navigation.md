---
id: 3
group: "app"
dependencies: [1, 2]
status: "completed"
created: 2026-12-03
skills:
  - swiftui
  - swiftdata
complexity_score: 6
complexity_notes: "Both platforms share one target, so views branch per platform. Kept as one task because the shell, scene storage and container wiring form a single integration point."
---
# Build the native app shell with a shared model container

## Objective
Replace `ContentView` with a platform-native shell (iOS `TabView` with the sidebar-adaptable style; macOS `NavigationSplitView`) for Today, Log, Foods and Weight, with per-window state restoration and the shared SwiftData container attached with undo enabled.

## Skills Required
swiftui (scenes, TabView/Tab API, NavigationSplitView, SceneStorage), swiftdata (container attachment with undo).

## Acceptance Criteria
- [ ] `AppSection` enum (`today`, `log`, `foods`, `weight`) with localized titles and SF Symbol names; `CaseIterable`, `Identifiable`, raw `String` values for scene storage.
- [ ] iOS: `TabView(selection:)` with a `Tab` per section and `.tabViewStyle(.sidebarAdaptable)`; each tab hosts a `NavigationStack` with a `ContentUnavailableView` placeholder.
- [ ] macOS: `NavigationSplitView` with a sidebar `List(selection:)` of sections and a detail placeholder; an `.inspector(isPresented:)` hidden by default; `.defaultSize` and a minimum frame.
- [ ] Selected section (and macOS sidebar visibility) stored in `@SceneStorage` per window.
- [ ] One `ModelContainer` built at launch: in-memory with `-ui-testing`, CloudKit when compiled with `HEALTHTRACKER_CLOUDKIT`, local otherwise; attached to the `WindowGroup` with an `UndoManager` on the main context.
- [ ] `ContentView.swift` deleted; `HealthTrackerTests` replaced with a meaningful test of the container choice.
- [ ] Sidebar rows and tabs carry `accessibilityIdentifier("section-<rawValue>")`.
- [ ] CI's macOS job builds and tests the app on the iOS Simulator and macOS.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Files under `HealthTracker/App/` and `HealthTracker/Sections/`. XcodeGen picks up `HealthTracker/` recursively.
- System styles only.
- If container creation fails, `fatalError` with the error.

## Input Dependencies
Task 1 (HealthStore API), task 2 (project wiring, compilation condition).

## Output Artifacts
`RootView`, `AppSection` and the container setup used by tasks 4 and 5.

## Implementation Notes
<details>
Test philosophy, "write a few tests, mostly integration": one unit test of the launch-argument → store-configuration choice is enough.

- `AppStore.configuration(arguments:)` returns a `StoreConfiguration`: `.inMemory` for `-ui-testing`; under `#if HEALTHTRACKER_CLOUDKIT` `.cloudKit(containerIdentifier: HealthStoreContainer.cloudKitContainerIdentifier)`; else `.local()`. `makeContainer()` wraps `HealthStoreContainer.make` and sets `container.mainContext.undoManager = UndoManager()`.
- Placeholders: `ContentUnavailableView(section.title, systemImage: section.systemImage, description: Text("Coming soon."))` with `.navigationTitle(section.title)`.
- `String(localized:)` for titles.
- CI is the compiler.
</details>
