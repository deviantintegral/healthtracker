---
id: 1
group: "feasibility"
dependencies: []
status: "completed"
created: 2026-12-24
skills:
  - swift
  - macos-scripting
complexity_score: 5
execution_profile: "demanding"
---
# Prove the PDF and web extractors on real files

## Objective
Carry out the plan's Stage 1: confirm on a Mac VM, before anything is built on them, that (a) PDFKit returns usable text positions for the six sampled restaurant PDFs, and (b) WebKit can load a JavaScript page without being shown and return its rendered text with positions. Record the findings in the plan so the extractor tasks build on facts.

## Skills Required
Swift scripting on macOS (PDFKit, WebKit) and the project's Mac VM runner (`scripts/mac-vm/run.sh`, `docs/mac-vm.md`).

## Acceptance Criteria
- [x] A throwaway Swift script reads each of the six PDFs listed in the plan's Notes ("Real Files for the Evaluation") with PDFKit on a Mac VM and prints, per file: page count, whether the document is locked, characters of text, and for one table page the text lines with their bounds. The files are downloaded on the VM into a temporary folder outside the repository and are never committed.
- [x] A throwaway Swift program loads at least four of the chain pages listed in the plan's Notes off screen, once with WebKit's `WebPage` and once with a `WKWebView` that is in no window, waits for the page to settle, and prints for each route: whether the load finished, the length of `document.body.innerText`, how many text nodes have a non-empty bounding rectangle, and whether nutrition words (Calories, Fat, Sodium, Protein) appear.
- [x] The plan file gains a "### Stage 1 Findings" subsection under Notes with: a table of the six PDFs (pages, text found, do numbers line up in columns by x position, anything odd such as rotated headers or text out of reading order); a table of the pages tried (route, rendered or not, nutrition text found, what blocked it); the chosen web route (`WebPage`, or a hidden `WKWebView` through a representable) with the reason; and the PDFKit calls that gave the most usable positions.
- [x] Verification: `grep -n "Stage 1 Findings" .ai/strikethroo/plans/90--restaurant-menu-import/plan-90--restaurant-menu-import.md` prints the heading, and the section names the chosen route in one sentence starting "Chosen web route:".
- [ ] If no real JavaScript page can be read by either route, the task ends with status `needs-clarification`, says so plainly in the findings and in its report, and changes nothing else: the plan requires stopping to tell the user.
- [ ] If `run.sh` exits 75 (no VM available), nothing is retried in a loop: the findings say "Not run: no Mac VM was available", name `WebPage` as the provisional route with the hidden `WKWebView` as fallback to be settled by task 11's tests in CI, and the task completes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- `scripts/mac-vm/run.sh sh CMD...` runs a command in the synced checkout on a guest and takes the whole VM; read `docs/mac-vm.md` for how to pass a script and get output back.
- PDFKit: `PDFDocument`, `PDFPage.string`, `PDFPage.characterBounds(at:)`, `PDFPage.selection(for:)`, `PDFSelection.selectionsByLine()`, `bounds(for:)`.
- WebKit: `WebPage` (`load`, `callJavaScript`), `WKWebView` (`evaluateJavaScript`), a non-persistent `WKWebsiteDataStore`. A command-line program needs a running main run loop (`NSApplication` or `RunLoop.main`).
- No repository code changes except the plan file's Notes.

## Input Dependencies
None.

## Output Artifacts
The "Stage 1 Findings" section in the plan, read by tasks 10, 11 and 19.

## Implementation Notes
<details>

Read `CLAUDE.md` first; its rules bind this task. Plan: `.ai/strikethroo/plans/90--restaurant-menu-import/plan-90--restaurant-menu-import.md`. UI and spoken text follows `docs/ui-text.md` (curly apostrophes, one … character, Title Case for buttons). CI fails on any build warning.

- Put scratch scripts in a temporary folder (not in the repository) and send them to the VM with the `sh` preset, for example by keeping them in an untracked, gitignored scratch path that rsync still carries, or by piping them over the command. Check `docs/mac-vm.md` and `scripts/mac-vm/run.sh` to see which is supported; do not add files to git.
- Download with `curl -L --fail -o` on the VM. If a link is dead, say so in the table and move on; restaurants move these files. Send a generic browser User-Agent and nothing that identifies the user or the project.
- For the web check, wait for the load to finish and then poll `document.body.innerText.length` every 500 ms until it is unchanged for 1.5 s or 20 s have passed. Collect text rectangles with a `TreeWalker` over text nodes and `Range.getBoundingClientRect()`.
- Pages to try: Swiss Chalet and Harvey's nutrition pages, McDonald's Canada (the nutrition calculator and one item page), A&W Canada and Tim Hortons menu or nutrition pages. Record the exact URLs tried.
- Vision OCR and Apple Intelligence do not work in the VM; neither is needed here.
- Keep the findings factual and short (two tables and a few bullets). Do not change any other part of the plan.
- Commit only the plan file change, with a Conventional Commit subject of 64 characters or fewer, for example `docs(plans): record plan 90 stage 1 findings`.

</details>
