---
id: 7
group: "docs"
dependencies: [3, 4, 5, 6]
status: "completed"
created: 2026-12-16
skills:
  - technical-writing
  - shell
complexity_score: 2
execution_profile: "docs-and-config"
---
# UI text glossary, README and UI test selection map

## Objective
Record the new wording in the glossary and README, and make PRs that touch `HealthTracker/Weight/` run the classes that now test it.

## Skills Required
Technical writing and shell (the selection script).

## Acceptance Criteria
- [ ] `docs/ui-text.md`: new **Trend Weight** row (use for the smoothed weight progress is measured from: the Weight header's "Trend Weight", "Trend 79.6 kg" in progress lines; don't use "Average Weight", "Smoothed Weight"); Goal Weight row's progress examples include the trend form ("Trend 79.6 kg · 2.4 kg to go · by Mar 12"); Weight row says "Log Weight" (button, form title) and "Log Weight…" (File menu).
- [ ] `README.md`: weight goal "Where it shows" describes the Weight header (trend weight, bar, change, opens My Goals) and the trend in progress lines; Today's description mentions the calorie bar and the Goal, Food, Active Energy, Remaining sum; the watch goal line example includes the trend. Remove the stale "Today (a Weight Goal row and inspector section)" mention if plan 69 hasn't already.
- [ ] `.github/scripts/ui-test-selection.sh`: the `HealthTracker/Weight/` line adds `WeightGoalTests TrendsTests ReminderTests`; `.github/scripts/ui-test-selection.sh --check` prints no warnings.
- [ ] `grep -rn "New Weight Entry" README.md docs/ui-text.md` returns nothing.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Canadian English; follow the existing table format of the glossary.

## Input Dependencies
Tasks 3–6 (final wording and test classes).

## Output Artifacts
Updated docs and test map.

## Implementation Notes
<details>
<summary>Guidance</summary>

- Read the map's format at the bottom of `.github/scripts/ui-test-selection.sh` (path prefix then class names or `$group` variables).
- CLAUDE.md needs no change.
</details>
