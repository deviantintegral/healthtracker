---
id: 5
group: "verification"
dependencies: [3]
status: "completed"
created: 2026-12-03
skills:
  - xcuitest
  - github-actions
complexity_score: 5
---
# Add the UI smoke test and CI steps for HealthStore tests and UI media

## Objective
Add a `HealthTrackerUITests` target that launches the app with an in-memory store, visits every section and attaches a screenshot of each, and extend CI to run HealthStore's tests, upload `.xcresult` bundles and export UI attachments as a `ui-media` artifact.

## Skills Required
xcuitest, github-actions.

## Acceptance Criteria
- [ ] `project.yml` has a `HealthTrackerUITests` target (`bundle.ui-testing`, iOS and macOS, `TEST_TARGET_NAME: HealthTracker`) in the `HealthTracker` scheme's test targets.
- [ ] The smoke test launches with `-ui-testing`, selects Today, Log, Foods and Weight (tab on iOS, sidebar on macOS), asserts each placeholder is shown, and attaches a screenshot named `<Section> (<platform>)` with `lifetime = .keepAlways`.
- [ ] CI's macOS job runs `swift test --package-path Packages/HealthStore`.
- [ ] Each `xcodebuild test` writes `-resultBundlePath` under `build/results/`; an `if: always()` step uploads them with `actions/upload-artifact` pinned to a commit SHA with a version comment.
- [ ] An `if: always()` step runs `xcrun xcresulttool export attachments` per bundle into `build/ui-media/<platform>/` and uploads them as the `ui-media` artifact.
- [ ] `actionlint` passes.
- [ ] CI passes and `ui-media` has a PNG per section per platform. If the macOS UI test can't drive the app on the hosted runner, it is skipped on macOS with a recorded reason (plan risk mitigation).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Find the latest `actions/upload-artifact` release and its tag commit SHA with `gh api`.
- `xcresulttool export attachments --path <bundle> --output-path <dir>` writes a `manifest.json` mapping file names to attachment names.

## Input Dependencies
Task 3: `section-<rawValue>` identifiers and the `-ui-testing` argument.

## Output Artifacts
The `ui-media` artifact for the PR's Screenshots section.

## Implementation Notes
<details>
Test philosophy, "write a few tests, mostly integration": one smoke test walking the critical path. No per-view tests.

- Prefer identifiers (`app.buttons["section-log"]`, sidebar `app.cells` / `app.outlines`), falling back to titles if `Tab` doesn't pass identifiers through.
- `waitForExistence(timeout: 10)` for assertions.
- macOS: `app.windows.firstMatch.screenshot()`; iOS: `XCUIScreen.main.screenshot()`.
</details>
