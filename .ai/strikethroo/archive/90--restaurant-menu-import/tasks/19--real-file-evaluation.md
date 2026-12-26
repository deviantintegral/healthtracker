---
id: 19
group: "verification"
dependencies: [11]
status: "completed"
created: 2026-12-24
skills:
  - swift
  - data-analysis
complexity_score: 4
execution_profile: "demanding"
---
# Real-file evaluation

## Objective
Measure the import on real restaurant files, as the plan's success criteria require: an opt-in test that reads local PDFs and links and reports what it found, run on a Mac VM against the six sampled PDFs and the chain pages, with ten rows per PDF checked against an independent reading of the same file.

## Skills Required
Swift test code in the app's unit test target, and careful comparison of extracted figures against a second tool's output.

## Acceptance Criteria
- [x] `HealthTrackerTests/MenuImportEvaluationTests.swift` has one test that is skipped unless an environment variable names a folder. It reads every `*.pdf` in the folder with `MenuPDFExtractor` and every link in an optional `links.txt` with `MenuPageLoader`, runs `MenuImportReader`, and prints a Markdown table: source, pages, foods read, columns recognised by rule, columns not recognised (with their headers), foods flagged, and the error if it failed. It never fails on a file's result and is not run in CI.
- [x] The six PDFs in the plan's Notes are downloaded into a folder outside the repository (on the Mac VM for the run, and on the Linux VM for checking) and are never committed; `git status --short` shows no PDF.
- [x] The evaluation is run on a Mac VM and its table is added to the plan under "### Evaluation Results" in Notes, with the date and the app commit.
- [x] For each PDF that imported, ten rows are checked: the first and last food, one per page, and one indented sub-row, comparing name, serving and every nutrient the import read against the same row in `pdftotext -layout <file> -` on the Linux VM. The plan records, per file, how many of the ten matched and what differed.
- [x] Any mismatch caused by a rule is fixed in HealthCore with a synthetic test that reproduces the layout (added to the fixtures generator when it is a layout no fixture has), and the evaluation is re-run. A file that still can't be read correctly is listed under "Known limits" in the results with the reason.
- [x] Each chain page in the plan's Notes is tried and listed with what happened (foods read, or why not: needs a choice made, blocked, no nutrition text in the rendered page).
- [x] Verification: `grep -n "Evaluation Results" .ai/strikethroo/plans/90--restaurant-menu-import/plan-90--restaurant-menu-import.md` prints the heading; the section has one row per PDF and per page tried; `cd Packages/HealthCore && swift test` passes. If `run.sh` exits 75 the test is still added, the results section says "Not run: no Mac VM was available", and the task completes with that stated as unverified.
- [x] Things earlier tasks asked this evaluation to watch, each answered in the results: whether real single-food pages (A&W, McDonald's) put a nutrient's value before or above its label, which the list reader doesn't read; whether the first section heading is lost when it sits well above the table; whether the page loader's table restyling (no wrapping, padding) changes what real pages yield; whether a site refuses the loader's separate PDF download when WebKit was allowed; and whether the second (un-hide) pass reads Swiss Chalet and Harvey's.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Read `docs/mac-vm.md` for `run.sh sh` and how to pass an environment variable to a test run (`xcodebuild` forwards variables prefixed `TEST_RUNNER_` to the test process).
- The plan's "Stage 1 Findings" names the exact URLs that worked in task 1; reuse them.
- Restaurant files are other people's documents: download for the run, quote only the rows needed in the results (a food name and its figures), never commit a file or a full extraction.
- Send a generic User-Agent and nothing identifying the user or project.

## Input Dependencies
Task 11 (`MenuPageLoader`), task 10 (`MenuPDFExtractor`), task 4 (`MenuImportReader`), task 1 (findings).

## Output Artifacts
The evaluation test, the "Evaluation Results" section (with any known limits) that task 20 puts into the README, and any HealthCore rule fixes with their tests.

## Implementation Notes
<details>

Read `CLAUDE.md` first; its rules bind this task. Plan: `.ai/strikethroo/plans/90--restaurant-menu-import/plan-90--restaurant-menu-import.md`. UI and spoken text follows `docs/ui-text.md` (curly apostrophes, one … character, Title Case for buttons). CI fails on any build warning.

- `pdftotext` is installed on the Linux VM (`/usr/bin/pdftotext`). It is an independent reading of the PDF's text, which is what makes the ten-row check meaningful; the Mac run's output for those rows can be printed by the test when a second variable asks for a food-name filter, or by printing every food as tab-separated lines into a file the run copies back.
- Do the arithmetic of "how many matched" by listing the rows, not from memory.
- Rule fixes must not special-case a restaurant by name. Describe the layout feature instead (for example "header cells rotated 90 degrees give one character per line").
- If a page needs a click or a choice to show values, that is out of scope: record it, don't work around it.
- Keep the results section short: two tables and a list of known limits.

</details>
