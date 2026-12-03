---
id: 2
summary: "Native iOS/macOS UI shell (Mac-assed on macOS) and a SwiftData storage layer with build-flag CloudKit sync"
created: 2026-12-03
---

# Plan: UI Shell and SwiftData / iCloud Sync Scaffolding

## Original Work Order

> We're going to create several plans using /st-create-plan - first, a plan for the initial UI and data storage scaffolding. Key requirements: follow Apple's default recommended iOS and macOS conventions wherever possible. The mac app should aim to follow John Gruber's philosophy of a "mac-assed app". No cross-platform UI toolkits.
>
> For data, we will have a database of information like logged meals, recorded food products, and weights. I don't want any custom remote server; all data sync should be through iCloud / Apple APIs. We don't need to define the schema - just how we will actually sync data.

## Plan Clarifications

| Question | Answer |
| --- | --- |
| iCloud/CloudKit needs a paid Apple Developer Program account, which doesn't exist yet. How should sync be handled? | Make it sync-ready but off for now. The store runs local-only until the user enrolls, then sync is switched on. CI stays unsigned. |
| Persistence stack? | SwiftData with CloudKit private-database mirroring. |
| Where does persistence code live? | A new Apple-only package, `Packages/HealthStore`, that depends on HealthCore. HealthCore stays Linux-buildable. |
| Top-level sections? | Today, Log, Foods, Weight (placeholders). Settings is separate: a Settings scene on macOS and a settings screen on iOS. |
| Which Mac-assed behaviors are in scope now? | All four offered: menu commands with keyboard shortcuts; a native Settings window; undo/redo through SwiftData; multiple windows with state restoration and standard sidebar, toolbar and inspector conventions. |
| How do we prove the storage plumbing works before the real schema exists? | A throwaway probe model in a `VersionedSchema` v1 with a migration-plan skeleton. Plan 3 (data model) replaces it, and no data compatibility is kept. |
| How is sync turned on? | A build-time flag only. It adds the iCloud entitlements and container and makes the store use CloudKit. There is no in-app toggle; sync follows the system iCloud settings. |
| Backwards compatibility? | None. Greenfield. The placeholder UI and HealthCore's API may change freely. |
| The GitHub repo now exists (public) and CI can run. Does anything change? | Auto-resolved (refinement, 2026-12-03): Self Validation now really pushes and watches CI. CI on `main` is the first run of plan 1's workflow, so failures in plan 1's jobs are fixed here if they surface. |
| How is the CloudKit configuration tested without a signed, entitled test process? | Auto-resolved: tests assert the `ModelConfiguration` values (CloudKit database and container identifier) without building a CloudKit-backed `ModelContainer`, which can fail or try to reach iCloud in an unsigned process. |
| How is UI-visible work shown in review? | User request (refinement): every PR with UI-visible changes embeds screenshots (and videos where a flow matters) in its description. CI exports XCUITest attachments as PNG/MP4; they are committed to the `pr-media` branch and linked from the PR. See the Strikethroo POST_EXECUTION hook. |

## Executive Summary

This plan replaces the single placeholder screen with a native app shell that follows Apple's platform conventions. iOS uses a tab bar with Today, Log, Foods and Weight, which becomes a sidebar on iPad. macOS uses a sidebar-based window that behaves like a proper Mac app: real menu bar commands with keyboard shortcuts, a standard Settings window, working undo/redo, multiple windows and state restoration. Everything is SwiftUI plus Apple frameworks only. AppKit or UIKit appear only through Apple's own bridging when SwiftUI lacks a capability, and there are no cross-platform UI toolkits.

On the data side, it adds a new Apple-only `HealthStore` Swift package that owns the SwiftData `ModelContainer`, a versioned schema with a migration plan, and the sync configuration. Sync uses SwiftData's built-in mirroring to the user's CloudKit private database, so there is no custom server and Apple handles authentication, transport, conflict resolution and offline queuing. There is no paid Apple Developer account yet, so CloudKit is behind a build-time flag that defaults to off. Today the app runs as a local-only store. Turning on the flag after enrolling adds the entitlements and container ID and switches the store to CloudKit without code changes.

The real schema (meals, food products, weights, daily totals, HealthKit exercise) is deliberately left to the data-model plan. This plan ships a single throwaway probe model only so the container, versioning, undo and sync switch can be tested end to end. It also records the CloudKit modelling rules the data-model plan must follow.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| One placeholder `ContentView` showing a HealthCore summary | Platform-native shell: iOS `TabView` (sidebar-adaptable on iPad) and macOS `NavigationSplitView` with Today, Log, Foods and Weight placeholder screens | Give later feature plans a home, built to Apple conventions |
| No menu commands | A `Commands` set: View-menu section switching (⌘1–⌘4), a toggle-sidebar command, standard Edit/Window/Help menus intact, and a focused-value plumbing for later commands | A Mac-assed app is keyboard- and menu-driven |
| No settings | macOS `Settings` scene (⌘,) and an iOS settings screen sharing one settings view | Platform-correct settings placement |
| No undo | SwiftData undo enabled on the shared container so ⌘Z/⇧⌘Z (and shake/three-finger undo on iOS) work | Standard Mac/iOS editing behaviour from day one |
| One window, no restoration | `WindowGroup` with multiple windows (Mac, iPad); selected section and navigation restored per scene | Mac-assed multi-window behaviour; iPad multitasking for free |
| No persistence | `Packages/HealthStore`: SwiftData container factory, `VersionedSchema` v1 with a probe model, migration-plan skeleton, in-memory/local/CloudKit store configurations | A tested storage foundation for the data-model plan |
| No sync | Build-flag-gated CloudKit private-database mirroring with container `iCloud.ca.furrypaws.healthtracker`; off by default and in CI | Sync only through Apple APIs; works without a paid account until enrolment |
| CI tests HealthCore (Linux) and the app (iOS Simulator, macOS) | CI also runs HealthStore tests and a UI smoke test on the macOS runner | Keep the new Apple-only code verified |

### Background

- Builds on plan 01 (archived): `Packages/HealthCore` (Foundation-only, Linux-tested), an XcodeGen `project.yml` with a multiplatform `HealthTracker` target (iOS 27 / macOS 27, bundle ID `ca.furrypaws.healthtracker`) and GitHub Actions CI. CI builds unsigned for the iOS Simulator and ad-hoc-signed for macOS.
- The GitHub repo `deviantintegral/healthtracker` now exists and is **public**, so macOS runner minutes are free and CI runs on every push and PR. Nothing secret, personal or account-specific may be committed.
- **No paid Apple Developer account.** Free personal teams cannot use the iCloud capability. CloudKit entitlements must therefore stay out of the default build, or signing and launch will fail locally and in CI.
- **SwiftData + CloudKit modelling rules** apply to the data-model plan, and are recorded here so it inherits them: no `@Attribute(.unique)` constraints; every stored property optional or defaulted; every relationship optional; no `.deny` delete rules; schema changes after production deployment must be additive (add, never rename or remove, in the CloudKit production environment).
- The Linux VM cannot build any of this. Only CI and the developer's Mac can compile and run the app and HealthStore.
- "Mac-assed app" (John Gruber) means a Mac app that behaves like a native Mac citizen: a complete and correct menu bar, keyboard shortcuts for everything common, standard windows/settings/undo, respect for system conventions, and no web or cross-platform look-and-feel.

## Architectural Approach

```mermaid
graph TD
  subgraph App["HealthTracker app target (SwiftUI)"]
    Scenes["Scenes: WindowGroup + Settings (macOS)"]
    Shell["RootView: iOS TabView / macOS NavigationSplitView"]
    Sections["Today · Log · Foods · Weight placeholders"]
    Commands["Commands: ⌘1–4, sidebar, focused values"]
    SettingsView["Shared SettingsView (sync status, debug probe tools)"]
  end
  subgraph Store["Packages/HealthStore (Apple-only)"]
    Factory["Container factory: inMemory / local / cloudKit(id)"]
    Schema["SchemaV1 (probe model) + MigrationPlan"]
  end
  Core["Packages/HealthCore (Foundation-only, Linux)"]
  Flag["Build flag (xcconfig): HEALTHTRACKER_CLOUDKIT"]
  CK[("iCloud private database\niCloud.ca.furrypaws.healthtracker")]

  Scenes --> Shell --> Sections
  Scenes --> Commands
  Scenes --> SettingsView
  Scenes -->|modelContainer, undo on| Factory
  Factory --> Schema
  Store --> Core
  Flag -->|entitlements + compile condition| Scenes
  Factory -.->|only when flag on| CK
```

### HealthStore Package

**Objective**: Own everything about how data is persisted and synced, isolated from UI code and testable on its own.

- New SwiftPM package at `Packages/HealthStore`, platforms iOS 27 / macOS 27, with library target `HealthStore` and test target `HealthStoreTests`. It depends on the local `HealthCore` package. It may import SwiftData and Foundation, but not SwiftUI, UIKit or AppKit.
- **Schema versioning from day one**: `SchemaV1` (a `VersionedSchema`) containing one probe model, and a `SchemaMigrationPlan` listing it. The probe model is trivial (for example a created-at date and a short label), follows the CloudKit rules above, and is clearly named and documented as temporary.
- **Container factory**: one entry point that builds the `ModelContainer` from the current schema and migration plan for one of three store configurations:
  - *in-memory*, for tests and previews;
  - *local*, an on-disk store in the app's default Application Support location (inside the sandbox container on macOS) with CloudKit explicitly disabled;
  - *CloudKit*, the same on-disk store with private-database mirroring to a given container identifier.
  The package has no compile-time flags. The app decides which configuration to request, so the package's behaviour is fully testable.
- Tests (Swift Testing) cover: container creation for in-memory and local (temporary directory) configurations; inserting, fetching and deleting probe records; undo and redo of an insert through the context's undo manager; and that the CloudKit configuration requests the expected container identifier. That last test inspects the `ModelConfiguration` only and never builds a CloudKit-backed container, because unsigned test processes lack the iCloud entitlement (see Plan Clarifications).

### Sync Configuration (Build-Time Switch)

**Objective**: Make CloudKit sync a configuration change, not a code change, while keeping today's unsigned and free-team builds working.

- An xcconfig layer (referenced from `project.yml`) defines a `HEALTHTRACKER_CLOUDKIT` setting, default `NO`. It reads an optional, gitignored local override file where the developer sets `HEALTHTRACKER_CLOUDKIT = YES` and their `DEVELOPMENT_TEAM` after enrolling.
- Two entitlements files:
  - a default one: App Sandbox on macOS (Apple's default for new Mac apps), plus the network client entitlement and user-selected read-only file access needed later;
  - a CloudKit one: the default entitlements plus iCloud (CloudKit service), the container `iCloud.ca.furrypaws.healthtracker` and push notifications (`aps-environment`).
  The flag selects which file `CODE_SIGN_ENTITLEMENTS` points at, and adds a Swift compilation condition the app uses to choose the CloudKit store configuration.
- The iOS `remote-notification` background mode is declared always (it does nothing without the entitlement), so CloudKit change pushes can wake the app once sync is on.
- No in-app sync toggle. Sync follows the system iCloud account and settings. Signed out of iCloud means SwiftData keeps working locally.
- The CloudKit schema is created in the Development environment automatically by SwiftData. Deploying it to Production (CloudKit Console) is a release-time step that gets documented, not automated.

### App Shell and Navigation

**Objective**: A navigation structure that each platform recognises as its own, ready for feature plans to fill in.

- A shared `Section` enumeration (Today, Log, Foods, Weight) with SF Symbols and localized titles drives both platforms.
- **iOS/iPadOS**: `TabView` using the `Tab` API with the sidebar-adaptable style, so iPhone shows a tab bar and iPad can show a sidebar. Each tab hosts a `NavigationStack` with a placeholder `ContentUnavailableView`-style screen. A settings button (toolbar, Today tab) presents the shared settings view in a sheet.
- **macOS**: `NavigationSplitView` with a source-list sidebar of the sections and a detail area per section, a standard toolbar with the system sidebar toggle, and an inspector column available (hidden by default) for later plans. Default window sizes and minimums follow standard Mac proportions.
- All placeholder screens use system styles only: default fonts, materials, colours and controls. No custom chrome, no hard-coded colours, Dynamic Type and Dark Mode respected, and accessibility labels on every control.
- The existing `ContentView` and its HealthCore demo usage are removed or folded into the Today placeholder.

### Mac-Assed Behaviours

**Objective**: Make the macOS app feel like a first-class Mac app from the first build.

- **Menus and shortcuts**: a `Commands` type adds a View-menu group to switch sections (⌘1–⌘4) for the focused window, alongside the standard Show/Hide Sidebar command. Standard File (New Window), Edit (Undo/Redo, Cut/Copy/Paste, Select All), Window and Help menus remain intact. `FocusedValue`/`focusedSceneValue` plumbing exposes the active window's state so later plans can add commands such as New Meal without restructuring. Every command is also reachable from the menu bar, not only by shortcut.
- **Settings**: a `Settings` scene (⌘,) with a tabbed layout (General, Sync) hosting the shared settings view. The Sync pane shows whether this build has CloudKit enabled and, when it does, the iCloud account status from CloudKit.
- **Undo/redo**: the shared model container is attached with undo enabled, so the Edit menu and ⌘Z/⇧⌘Z work for SwiftData changes in every window. iOS gets shake/three-finger undo automatically.
- **Multiple windows and restoration**: `WindowGroup` supports multiple windows on macOS and iPadOS, all sharing one container. Each window keeps its own selected section, sidebar visibility and navigation in `@SceneStorage`, so they are restored on relaunch. macOS state restoration is left to the system defaults (no custom handling).
- **Debug probe tools** (DEBUG builds only): a Developer section in settings to add or delete probe records and show their count. This lets the user verify local persistence, undo and, once sync is on, cross-device sync. It is removed with the probe model in the data-model plan.

### Project and CI Integration

**Objective**: Wire the new package and settings into the generated project and keep everything verified on CI.

- `project.yml`: add the `HealthStore` local package and the app dependency, the xcconfig files, entitlements selection, the background-mode Info.plist entry and a UI test target (`HealthTrackerUITests`) in the shared scheme.
- **UI smoke test**: a minimal XCUITest that launches the app with an in-memory store (via a launch argument) and checks that the four sections exist and can be selected. It attaches a screenshot per section to the test result. It runs on the iOS Simulator and macOS.
- `.github/workflows/ci.yml` macOS job: add a step running HealthStore's tests (`swift test` with `Packages/HealthStore` as the package path, on the selected Xcode toolchain) and upload the `.xcresult` bundles as artifacts. A following step exports the smoke test's screenshot (and any screen-recording) attachments to PNG/MP4 files with `xcrun xcresulttool export attachments` and uploads them as a separate, small `ui-media` artifact so they can be embedded in the PR description (see Plan Clarifications). CloudKit stays off in CI. CI's `push` trigger already runs only for `main`, so pushes to the `pr-media` branch (PR images and videos only) start no CI.
- `.gitignore`: add the local xcconfig override file.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Sandboxed macOS app with ad-hoc signing in CI**: App Sandbox entitlements with `CODE_SIGN_IDENTITY=-` may behave differently from free-team signing, or tests may fail to launch.
    - **Mitigation**: Verify on the first CI run. If the sandboxed test host won't launch under ad-hoc signing, disable the sandbox entitlement only for the CI build via an xcconfig override, and record why.
- **SwiftData under `swift test`**: running SwiftData from a plain SwiftPM test process on macOS may need the Xcode toolchain or may not resolve the default store location.
    - **Mitigation**: Tests use in-memory or explicit temporary-directory stores only. If `swift test` is still problematic, run the HealthStore tests through `xcodebuild test` on its package scheme instead.
- **CloudKit path can't be exercised without a paid account**: the CloudKit configuration and entitlements are unverified until enrolment.
    - **Mitigation**: Unit-test that the CloudKit configuration is built correctly. Document a manual verification checklist (two devices, add a probe record, confirm it appears) for when the flag is first turned on.
- **CloudKit schema restrictions discovered late**: the data-model plan could design something CloudKit can't mirror.
    - **Mitigation**: The probe model already uses the CloudKit rules, and the rules are written into CLAUDE.md for the data-model plan to follow.
</details>

<details>
<summary>Implementation Risks</summary>

- **No local compile on Linux**: all Swift in this plan except HealthCore is only compiled on CI or the Mac.
    - **Mitigation**: Keep each change small, push and check CI after each logical step, and report anything unverified honestly.
- **macOS UI tests on hosted runners**: XCUITest on macOS needs the runner to allow UI automation (Accessibility/Automation permissions), and an ad-hoc-signed test runner may be blocked.
    - **Mitigation**: Check on the first CI run. If the macOS UI test can't drive the app, keep the macOS unit tests, run the UI smoke test on the iOS Simulator only, and record why in the plan and README.
- **Shortcut conflicts**: custom shortcuts can collide with system or standard menu shortcuts.
    - **Mitigation**: Use only ⌘1–⌘4 for sections (a common Mac convention for view switching) and leave the standard bindings (⌘N New Window, ⌘, Settings, ⌘Z) untouched until a feature plan claims ⌘N.
- **Probe model left behind**: temporary code could leak into the real schema.
    - **Mitigation**: Name and document the probe model and debug tools as temporary. The data-model plan's work order explicitly removes them.
</details>

## Success Criteria

### Primary Success Criteria

1. CI passes on GitHub: the Linux HealthCore job, and the macOS job, which builds and tests the app for the iOS Simulator and macOS, runs HealthStore's tests and runs the UI smoke test, all with CloudKit off.
2. HealthStore tests pass for in-memory and local stores, cover insert, fetch, delete and undo/redo of probe records, and confirm the CloudKit configuration targets `iCloud.ca.furrypaws.healthtracker`.
3. The UI smoke test shows all four sections (Today, Log, Foods, Weight) reachable on both iOS and macOS, with screenshots in the uploaded results, and those screenshots are embedded in the plan's PR description.
4. The default build carries no iCloud/CloudKit entitlements. Setting `HEALTHTRACKER_CLOUDKIT = YES` in the local override switches the entitlements file and the store configuration with no source edits.
5. On macOS the View menu contains the section commands with ⌘1–⌘4, Settings opens with ⌘, as a separate window, and the standard Edit menu's Undo/Redo is wired to SwiftData.
6. No third-party or cross-platform UI dependencies are added. HealthCore still contains no Apple-only imports, and `swift test` still passes for it on Linux.

## Self Validation

1. On Linux, run `swift test` in `Packages/HealthCore` and confirm exit code 0.
2. Run `grep -rnE 'import (SwiftUI|UIKit|AppKit|HealthKit|SwiftData|CloudKit)' Packages/HealthCore` and confirm no matches. Run `grep -rnE 'import (SwiftUI|UIKit|AppKit)' Packages/HealthStore` and confirm no matches.
3. Parse `project.yml` with a YAML parser and confirm it declares the `HealthStore` package, the app dependency on it, the UI test target in the scheme and the xcconfig and entitlements settings. Run `actionlint .github/workflows/ci.yml` and confirm no findings.
4. Inspect both entitlements files with `plutil -lint`, or parse them with Python `plistlib`. Confirm the default one has no `com.apple.developer.icloud-*` or `aps-environment` keys, and the CloudKit one has them with `iCloud.ca.furrypaws.healthtracker`.
5. Confirm with `git check-ignore -v` that the local xcconfig override path is ignored, and that no `Package.swift` adds a remote dependency (`grep -n 'url:' Packages/*/Package.swift` returns nothing).
6. Push the branch, then use `gh run watch` / `gh run view --log-failed` to confirm every CI job passes. Download the `.xcresult` artifacts with `gh run download`, extract the smoke-test screenshot attachments with `xcrun xcresulttool` (on a Mac or the runner) or check the test summary, and confirm each section screenshot shows the expected title. Download the `ui-media` artifact, commit the files to the `pr-media` branch under `pr-<number>/`, and embed them in the PR description as `raw.githubusercontent.com` links. Confirm the images render with `gh pr view --web`, or fetch each URL and check for HTTP 200. If any job fails, report it with the log excerpt instead of claiming success.
7. Record clearly that the CloudKit-enabled path is **not verified** until the user enrols and runs the documented two-device checklist.

## Documentation

Yes, this plan updates documentation:

- **README.md**: describe the app structure (HealthCore, HealthStore, app shell), how storage and sync work, and how to turn on iCloud sync after enrolling (local xcconfig override, team ID, CloudKit Console schema deploy before release). Include the manual two-device sync checklist.
- **CLAUDE.md**: add conventions:
  - HealthStore is Apple-only and never imports UI frameworks; HealthCore stays Foundation-only.
  - Models follow the CloudKit rules (no unique constraints, optional/defaulted properties, optional relationships, no `.deny`, additive-only changes once deployed).
  - Every schema change goes through a new `VersionedSchema` and the migration plan.
  - SwiftUI and Apple frameworks only; AppKit/UIKit only via representables where SwiftUI lacks a capability; no cross-platform UI toolkits.
  - macOS features need menu-bar commands and shortcuts, and must respect undo and multi-window.
  - Don't commit CloudKit entitlements into the default build.
  - Add the HealthStore test command to the Commands section.

## Resource Requirements

### Development Skills

SwiftUI scene, navigation and commands APIs; SwiftData (versioned schemas, migration plans, `ModelConfiguration` CloudKit options, undo); CloudKit entitlements and container setup; XcodeGen settings, xcconfig layering and entitlements; XCUITest; GitHub Actions.

### Technical Infrastructure

- Apple frameworks only: SwiftUI, SwiftData, CloudKit (account status only), XCTest/XCUITest, Swift Testing. **No new third-party dependencies.**
- Existing tools: XcodeGen, Xcode 27.2 on the `xcode-27` runner, `actionlint`, `gh`.
- New CI usage: `actions/upload-artifact` for `.xcresult` bundles. Confirm the action name and pin its version during review, as with the other actions.

### External Dependencies

- Apple Developer Program enrolment (user action, later) to turn on CloudKit. Until then the CloudKit container ID is reserved in configuration only.

## Notes

- The real data model (meals, food products, weights, daily totals, HealthKit exercise) is out of scope and belongs to the data-model plan, which must also remove the probe model and debug tools.
- HealthKit, label scanning and any network or AI integration are out of scope.
- ⌘N stays as the system New Window until a feature plan introduces a primary "new" action (for example New Meal) and decides its shortcut mapping.

### Change Log

- 2026-12-03: Refined after the GitHub repo was created. Noted the public repo and live CI, limited the CloudKit test to inspecting `ModelConfiguration`, added a macOS UI-automation risk, and added CI export of smoke-test screenshots/videos for embedding in PR descriptions.

## Task Dependencies

```mermaid
graph TD
    001[Task 01: HealthStore package] --> 002[Task 02: Project wiring and CloudKit switch]
    001 --> 003[Task 03: App shell and container]
    002 --> 003
    003 --> 004[Task 04: Commands and Settings]
    003 --> 005[Task 05: UI smoke test and CI]
    001 --> 006[Task 06: Documentation]
    002 --> 006
    004 --> 006
    005 --> 006
```

## Execution Blueprint

**Validation Gates:**
- Reference: `.ai/strikethroo/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Storage package
**Parallel Tasks:**
- ✔️ Task 01: Create the HealthStore package (schema v1, migration plan, container factory)

### ✅ Phase 2: Project wiring
**Parallel Tasks:**
- ✔️ Task 02: Wire HealthStore and the CloudKit build switch into the project (depends on: 01)

### ✅ Phase 3: App shell
**Parallel Tasks:**
- ✔️ Task 03: Build the native app shell with a shared model container (depends on: 01, 02)

### ✅ Phase 4: Commands, settings and verification
**Parallel Tasks:**
- ✔️ Task 04: Add menu commands, Settings and the debug probe tools (depends on: 03)
- ✔️ Task 05: Add the UI smoke test and CI steps for HealthStore tests and UI media (depends on: 03)

### ✅ Phase 5: Documentation
**Parallel Tasks:**
- ✔️ Task 06: Document the app structure, sync switch and new conventions (depends on: 01, 02, 04, 05)

### Post-phase Actions
After each phase: commit, push, and confirm CI on the plan's PR (app code compiles only on CI).

### Execution Summary
- Total Phases: 5
- Total Tasks: 6

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-03

### Results
All 6 tasks are complete on branch `feature/02--ui-shell-swiftdata-icloud-sync-scaffolding` (PR #21, stacked on the CI speed PR #20). Deliverables:
- The Apple-only `HealthStore` package: a versioned schema with the temporary probe model, a migration plan, a container factory for in-memory, local and CloudKit stores, and 4 Swift Testing tests.
- The `HEALTHTRACKER_CLOUDKIT` xcconfig switch, which selects the iOS or macOS CloudKit entitlements and adds a compilation condition.
- The native shell: an iOS `TabView` with the sidebar-adaptable style and a macOS `NavigationSplitView` with an inspector. Each window keeps its state in `@SceneStorage`, and the container is shared with per-window undo.
- View menu ⌘1–⌘4, a Settings scene and an iOS settings sheet, with the Sync status and DEBUG probe tools.
- The `HealthTrackerUITests` smoke test with screenshots.
- CI steps for HealthStore tests, the `.xcresult` upload and the `ui-media` export.
- README and CLAUDE.md updates.

CI passed on macOS and the iOS Simulator, and the screenshots are embedded in PR #21.

### Noteworthy Events
- The orchestrator executed the tasks inline instead of dispatching a sub-agent per task. The tasks were tightly coupled and none of the app code compiles on Linux, so CI acted as the compiler after each phase. Task-execution routing is disabled in `config.yaml`.
- `create-feature-branch.cjs` skipped branch creation because execution started from the CI branch, not `main`. The plan branch was created by hand on top of `ci/faster-macos-runs` so the PRs stack.
- Deviation: the default build has no entitlements file.
  - The macOS sandbox, outgoing network and user-selected read-only file access come from build settings in the `ENABLE_APP_SANDBOX` family, which apply to macOS only.
  - The CloudKit entitlements are split into iOS and macOS files because the push key differs by platform.
  - Self Validation step 4 was run against those two files.
- All CI jobs passed on the first full run (47192804224). The macOS UI test drove the ad-hoc-signed, sandboxed app on the hosted runner, so the plan's fallback for macOS UI automation wasn't needed.
- Code review gate result (verbatim, with the reviewer's long stdout elided): `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. ... codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped."}`. Permission prompts blocked the headless `claude` reviewer from writing its readiness file.
- Because the gate didn't run, an independent sub-agent review following the `st-code-review` procedure ran instead. The gate did not certify it. It produced 3 findings:
  - Acted on (minor, high confidence): `HealthTrackerTests` used its own `#if HEALTHTRACKER_CLOUDKIT`, which the test target never receives, so the test would fail with the flag on. Fixed by exposing `AppStore.isCloudKitBuild` and asserting against it.
  - Deferred (minor, medium confidence): on iPadOS, two windows active at once could route undo to the wrong window's stack. Only the DEBUG probe tools edit data today. Plan 3, which adds the real forms, should register edits with the editing window's undo manager.
  - Not acted on (info): the plan's "two entitlements files" wording versus the build-settings approach above. This is intentional and documented in the README.

### Necessary follow-ups
- Turn on `HEALTHTRACKER_CLOUDKIT` after Apple Developer Program enrolment and run the README's two-device checklist. The CloudKit build, its entitlements merge with the sandbox build settings, and signing are all unverified.
- Check manually on a Mac: ⌘1–⌘4, the ⌘, Settings window, Edit > Undo of probe records, multiple windows and their restoration. Check the iPad sidebar layout.
- Plan 3: handle per-window undo routing for edits in multiple iPad windows (review finding 2).
