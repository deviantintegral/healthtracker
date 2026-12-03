---
id: 3
group: "app"
dependencies: [2]
status: "completed"
created: 2026-12-03
skills:
  - xcodegen
  - swiftui
complexity_score: 5
complexity_notes: "Cannot be compiled on Linux; correctness is checked structurally here and fully only on CI/Mac."
execution_profile: "standard-implementation"
---
# Create the XcodeGen multiplatform SwiftUI app

## Objective
Define a minimal `HealthTracker` SwiftUI app for iOS 27 and macOS 27 with XcodeGen, depending on the local HealthCore package and including a minimal unit test target.

## Skills Required
xcodegen (project.yml spec), swiftui (App/View basics).

## Acceptance Criteria
- [x] `project.yml` exists at the repo root and parses: `python3 -c 'import yaml; d=yaml.safe_load(open("project.yml")); print(d["name"], sorted(d["targets"]))'` prints `HealthTracker` and includes `HealthTracker` and `HealthTrackerTests`.
- [x] `grep -nE 'ca\.furrypaws\.healthtracker|27\.0' project.yml` shows the bundle ID and both deployment targets.
- [x] `HealthTracker/HealthTrackerApp.swift` and `HealthTracker/ContentView.swift` exist; `ContentView` imports and uses `HealthCore` (`DailySummarizer`).
- [x] `HealthTrackerTests/` has one test file that imports `HealthCore` and `@testable import HealthTracker`.
- [x] `swiftc -parse HealthTracker/*.swift HealthTrackerTests/*.swift` exits 0 on Linux (syntax check only; imports aren't resolved).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- XcodeGen spec reference: https://github.com/yonaskolb/XcodeGen/blob/master/Docs/ProjectSpec.md
- Project name `HealthTracker`. `options.deploymentTarget: { iOS: "27.0", macOS: "27.0" }`, `options.bundleIdPrefix: ca.furrypaws`.
- `packages: { HealthCore: { path: Packages/HealthCore } }`.
- Target `HealthTracker`: `type: application`, `supportedDestinations: [iOS, macOS]` (multiplatform single target), sources `HealthTracker`, dependency `- package: HealthCore`, settings `PRODUCT_BUNDLE_IDENTIFIER: ca.furrypaws.healthtracker`, `INFOPLIST_KEY_CFBundleDisplayName: HealthTracker`, `GENERATE_INFOPLIST_FILE: YES`, `MARKETING_VERSION: "0.1.0"`, `CURRENT_PROJECT_VERSION: "1"`, `SWIFT_VERSION: "6.0"`.
- Target `HealthTrackerTests`: `type: bundle.unit-test`, `supportedDestinations: [iOS, macOS]`, sources `HealthTrackerTests`, dependencies on target `HealthTracker` and package `HealthCore`, `GENERATE_INFOPLIST_FILE: YES`.
- A shared scheme `HealthTracker` that builds the app and has `HealthTrackerTests` in its test action (`schemes:` section, or target-level `scheme: { testTargets: [HealthTrackerTests] }`).
- No signing team. Signing is disabled from the command line in CI. Don't add `DEVELOPMENT_TEAM`.

## Input Dependencies
Task 2: `Packages/HealthCore` with the public `DailySummarizer`, `HealthSample` and `DailySummary` API.

## Output Artifacts
`project.yml`, `HealthTracker/`, `HealthTrackerTests/`, and the scheme name `HealthTracker` used by CI (task 4).

## Implementation Notes
<details>
1. Write `project.yml` following the Technical Requirements. If you're unsure whether `supportedDestinations` is valid for your XcodeGen version, check the ProjectSpec doc linked above. Multiplatform targets via `supportedDestinations` have been supported since XcodeGen 2.36. Don't create separate iOS/macOS targets.
2. `HealthTracker/HealthTrackerApp.swift`: `import SwiftUI` and `@main struct HealthTrackerApp: App { var body: some Scene { WindowGroup { ContentView() } } }`.
3. `HealthTracker/ContentView.swift`: `import SwiftUI` and `import HealthCore`. A view that builds two or three hard-coded `HealthSample`s, calls `DailySummarizer.summarize(_:calendar: .current)`, and shows the title "HealthTracker" and a `List` of each summary's average formatted with `.formatted()`. Add a `#Preview`.
4. `HealthTrackerTests/HealthTrackerTests.swift`: Swift Testing or XCTest (Xcode 27 supports both). One test confirming `DailySummarizer` is reachable from the app target, e.g. summarizing one sample yields one summary. Keep it to one test. Its job is to give CI something to run on the simulator and macOS, not to cover logic again.
5. Run the acceptance checks. If `python3 -c 'import yaml'` fails, install it with `sudo apt-get install -y python3-yaml`. Don't run `xcodegen` on Linux; it isn't required.
</details>

Outcome: project.yml + SwiftUI app + one Swift Testing test; structural checks pass, not compiled (no Xcode on Linux). Orchestrator removed the HealthCore package dependency from HealthTrackerTests to avoid linking it into both the host app and the hosted test bundle; the tests still `import HealthCore` via the host. Unverified until CI/Mac: TEST_HOST for the multiplatform test target, platform auto-detection.
