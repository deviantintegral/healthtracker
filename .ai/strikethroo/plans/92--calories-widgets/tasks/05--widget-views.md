---
id: 5
group: "widget"
dependencies: [1, 2]
status: "completed"
created: 2026-12-29
skills:
  - swiftui
  - widgetkit
complexity_score: 5
execution_profile: "standard-implementation"
---
# Extension: the Calories widget's views

## Objective
Draw HealthCore's states in every family, with redaction and evidence images.

## Skills Required
swiftui, widgetkit

## Acceptance Criteria
- [x] iOS has small, medium, circular, rectangular and inline; macOS has small and medium.
- [x] Every figure is `privacySensitive`, the VoiceOver label drops the figures when redacted, and the placeholder has no numbers.
- [x] A unit test in `HealthTrackerTests` renders each family in its main states and attaches the images, and fails when one doesn't render.
- [x] CI's builds pass with no warnings, and the images in `ui-media` show no cut-off text.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTrackerWidgets/`, `HealthTrackerTests/CaloriesWidgetViewTests.swift`, `project.yml` (the views compile into the test target).

## Input Dependencies
Task 1's states and task 2's target.

## Output Artifacts
The widget, and the pull request's screenshots.

## Implementation Notes
<details>
Views take the family as a parameter. Use `ImageRenderer`. States: left, over, no goal, incomplete macros, waiting, no data, large kJ. Write a few tests, mostly integration. Test custom logic, critical paths, edge cases, error conditions and integration points. Don't test framework or library behaviour, trivial accessors or static configuration. Combine related scenarios in one test.
</details>
