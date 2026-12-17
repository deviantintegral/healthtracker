---
id: 8
group: "wrap-up"
dependencies: [3, 4, 5, 6, 7]
status: "completed"
created: 2026-12-16
skills:
  - xcuitest
  - technical-writing
complexity_score: 4
execution_profile: "standard-implementation"
---
# Evidence tests, test map and documentation

## Objective
Capture the plan's UI evidence, keep CI test selection accurate, and update CLAUDE.md and README.

## Skills Required
XCUITest evidence tests and documentation.

## Acceptance Criteria
- [ ] Evidence tests (`testEvidence…`, launched once per seed, colour scheme switched with `setAppearance(_:in:)`) capture with realistic seeded data, on iPhone and Mac: the Log with the summary (goal left, over, no goal); day labels Today, Yesterday, an older day, and the date popover; the time-ordered day; Move To open and after; the editor's Meal and Date fields and the Log on the target day; the Mac Food menu's Move To; the + menu and the Mac File command.
- [ ] One evidence test at an accessibility size (`-UIPreferredContentSizeCategoryName`) captures the Log with a Log Again banner, Add Food and the amount screen, light and dark.
- [ ] XCUITest recordings of the day-bar swipe, Move To plus undo, and the iPhone editor move.
- [ ] `.github/scripts/ui-test-selection.sh --check` prints no warning; any new class is in the `log` group.
- [ ] CLAUDE.md: the empty-meals line names the meal order rule in `EmptyMeals`; the re-logging line names Move To and task 2's helper as callers of `FoodEntry.move`. README updated where it describes the Log's toolbar, day navigation or moving foods.
- [ ] PR body embeds the media per `POST_EXECUTION.md`; `ui-evidence` label added once for iPad, then removed; every screen meets Demo Readiness or is listed as unverified.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
README "UI test selection" rules; each test within the 5-minute allowance.

## Input Dependencies
Tasks 3–7.

## Output Artifacts
Evidence tests, map entry if needed, CLAUDE.md and README edits, PR media.

## Implementation Notes
<details>
Download media with `gh run download <run-id> -n ui-media`. Add Food and the amount screen belong to plans 68 and 70; only screenshot them here.

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases of core functionality and integration points. Don't test framework behaviour, trivial getters or obvious code. Combine related scenarios into a few tests.
</details>
