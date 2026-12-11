---
id: 9
group: "docs"
dependencies: [3]
status: "completed"
created: 2026-12-10
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# README and CLAUDE.md: UI test time budget

## Objective
Document the budget report and the new test-writing rules.

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] README.md: a "UI test time budget" subsection under the CI section: what the table shows, that it is report only, how a class's budget is set (slowest measured full run +15%, rounded up to 5 s; launches exact), and how to refresh `ui-test-budget.txt` and `ui-test-durations.txt` from a full run's logs (`ui-test-budget.sh`, `ui-test-durations.sh`).
- [ ] CLAUDE.md, in the existing "UI tests" bullet: a new gate check goes into the existing flow with the same launch settings instead of a new test with its own launch; a merged flow labels its stages (`XCTContext.runActivity`) and its parts stay within 180 s of iPhone CI time; helper loops stop when done (never `for … where`); a new class gets a line in `ui-test-budget.txt`, and a launch-budget warning is answered by extending a flow or raising the line on purpose.
- [ ] Text follows the house style (plain, short sentences; see existing README CI subsections). `grep -n "ui-test-budget" README.md CLAUDE.md` shows both.

## Technical Requirements
Edit only README.md and CLAUDE.md. Don't edit `docs/mac-vm.md`.

## Input Dependencies
Task 3 (script and file names, behaviour).

## Output Artifacts
README.md and CLAUDE.md edits.

## Implementation Notes
<details>
- Read the README's CI section ("UI test selection", "UI test shards" etc.) and put the new subsection beside them.
- Keep CLAUDE.md additions compact: it is already long.
- Do not commit; the coordinator commits.
</details>
