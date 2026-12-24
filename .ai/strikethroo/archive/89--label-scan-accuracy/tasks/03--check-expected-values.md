---
id: 3
group: "evaluation"
dependencies: []
status: "completed"
created: 2026-12-22
skills:
  - data-verification
complexity_score: 3
execution_profile: "docs-and-config"
---
# Check the fixtures' expected values against the photos

## Objective
Check every value in the five `expected.json` files against that fixture's front and panel photos, correct any that are wrong, and produce the list the user confirms in the PR.

## Skills Required
data-verification: reading photos of nutrition labels and comparing them with JSON values.

## Acceptance Criteria
- [ ] Every field of every `LabelScanningEvaluation/Fixtures/*/expected.json` (name, brand, net quantity, basis, serving name, grams or millilitres, each nutrient) has been compared with `front.jpg` and `panel.jpg` by looking at the images.
- [ ] A nutrient the panel prints but `expected.json` lacks is added; one the panel doesn't print is removed; a wrong value is corrected. Units are canonical (README step 6 in `LabelScanningEvaluation/Fixtures/README.md`).
- [ ] The task's report contains a Markdown section for the PR: one table per fixture with each field, its expected value and what the photo shows, and a list of corrections (or "No corrections").
- [ ] `status` stays `draft` and the `note` field stays, in every file. Task 12 sets `verified` after the user confirms.
- [ ] `cd Packages/HealthCore && swift test` still passes, and the changed files are valid JSON (`python3 -m json.tool <file>` exits 0 for each).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
The Read tool on the fixture JPEGs; JSON edits only.

## Input Dependencies
None.

## Output Artifacts
Corrected `expected.json` files (if any corrections), and the per-fixture list for the PR description.

## Implementation Notes
<details>

- Fixtures: `dole-pineapple-passion-mango-cocktail`, `doritos-nacho-cheese`, `just-soup-broccoli-cheese`, `old-el-paso-stand-n-stuff-taco-kit`, `wowbutter-creamy`.
- The plan's author already compared the Doritos, Just Soup and Old El Paso nutrient values with their panel photos and found them matching. Check them again anyway, and check Dole and WowButter fully.
- `name` is the everyday name (plan 55): the product line, then the variety or flavour, using only words on the package, repeating the brand when it is the product line. Do not change a name unless a word in it is not on the package; list any doubt for the user instead.
- Panels are bilingual. Values are per the panel's stated serving. "0 g" is a value: include it. A nutrient printed only as a % Daily Value has no amount: leave it out.
- If a photo is too small to read a value with confidence, say so in the list. Do not guess.
- Never edit photos. Never set `status` to `verified` in this task.

</details>
