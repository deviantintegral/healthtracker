---
id: 10
group: "extraction"
dependencies: [1, 4]
status: "completed"
created: 2026-12-24
skills:
  - swift
  - pdfkit
complexity_score: 4
execution_profile: "standard-implementation"
---
# PDF text extractor

## Objective
Read a PDF's text with its positions into a `MenuDocument` using PDFKit, and refuse the PDFs that can't be read, each with its own reason.

## Skills Required
Swift in the app target with PDFKit, tested in the app's unit test target on macOS.

## Acceptance Criteria
- [x] New folder `HealthTracker/RestaurantImport/` holds `MenuPDFExtractor` with `static func document(from data: Data, fileName: String?) throws(MenuPDFError) -> MenuDocument`: runs are one per text line fragment (or word), with page index and a top-left-origin box (PDFKit's bottom-left origin is flipped using the page's bounds), using the PDFKit calls task 1's findings say gave the most usable positions.
- [x] `hints.documentTitle` comes from the PDF's title attribute and `hints.fileName` from the argument.
- [x] `MenuPDFError` cases: `.notAPDF`, `.locked` (needs a password), `.noText` (fewer than 20 characters of text in the whole document: a scan), `.tooLarge` (over 20 MB or 200 pages). Each has a message for the import sheet with a next step, following `docs/ui-text.md`.
- [x] The fixtures folder `Packages/HealthCore/Tests/HealthCoreTests/Fixtures/RestaurantMenus` is added to the `HealthTrackerTests` bundle as a folder resource in `project.yml`, and a helper in the test target loads a fixture by name.
- [x] `HealthTrackerTests/MenuPDFExtractorTests.swift`: for each of `standard-en`, `reordered-fr` and `no-serving-allergens`, extracting `pdfs/<name>.pdf` and reading it with `MenuImportReader.read` gives items equal to `expected/<name>.json`; a locked PDF and an image-only PDF made in the test with PDFKit and CoreGraphics give `.locked` and `.noText`; random bytes give `.notAPDF`.
- [x] Verification: `scripts/mac-vm/run.sh build` passes with no warnings and `scripts/mac-vm/run.sh macos --changed` runs the new unit tests green (exit 75: say so, and the PR's CI is the check).
- [x] Per the plan's "Stage 1 Findings": runs are words, made by splitting `PDFPage.string` and taking `selection(for:)` then `bounds(for:)` for each word; `characterBounds(at:)` and `selectionsByLine()` are not used; a rotated word keeps its tall, narrow box. The `rotated-headers` fixture PDF is included in the fixture test.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- App code can't be built in the Linux VM. Use the Mac VMs (`docs/mac-vm.md`); never claim it works unbuilt.
- The Xcode project is generated: edit `project.yml`, never commit `*.xcodeproj`. Look at how `HealthTrackerTests` declares sources and resources there, and at xcodegen's `type: folder` / `buildPhase: resources` options.
- PDFKit only (`PDFDocument`, `PDFPage`); no AppKit or UIKit view classes. Run the extraction off the main actor.
- Read the plan's "Stage 1 Findings" before choosing the PDFKit calls.

## Input Dependencies
Task 1 (findings), task 4 (`MenuImportReader`), task 2 (types and fixtures).

## Output Artifacts
`MenuPDFExtractor`, `MenuPDFError`, the fixtures resource in the test bundle, for tasks 11, 12 and 19.

## Implementation Notes
<details>

Read `CLAUDE.md` first; its rules bind this task. Plan: `.ai/strikethroo/plans/90--restaurant-menu-import/plan-90--restaurant-menu-import.md`. UI and spoken text follows `docs/ui-text.md` (curly apostrophes, one … character, Title Case for buttons). CI fails on any build warning.

- If the items don't match because of a rule in HealthCore (real PDFKit geometry differs from the generator's layout), fix the rule in `Packages/HealthCore/Sources/HealthCore/RestaurantMenus/` and keep `swift test` green there; say what changed in your report.
- A locked PDF: `PDFDocument.isLocked` after init. Write one in the test with `PDFDocument.write(to:withOptions:)` and a user password option.
- An image-only PDF: draw a filled rectangle or a rendered page image into a CoreGraphics PDF context.
- Suggested messages (adjust to the glossary): locked: "This PDF is locked with a password. Import an unlocked copy."; no text: "This PDF is a scan with no text to read. Try the restaurant’s web page, or use Scan Food with a photo of one food."; too large: "This PDF is too large to read. Try the restaurant’s web page instead."; not a PDF: "That file isn’t a PDF. Choose the restaurant’s nutrition PDF."
- Add nothing to `.github/scripts/ui-test-selection.sh` here; task 18 maps the new folder.

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and error conditions in core functionality, integration points and complex validation; do not test framework behaviour, simple CRUD, trivial getters/setters, static configuration or anything that would break immediately if wrong. Combine related scenarios into one test where it reads well; favour critical-path coverage over per-method tests. Use Swift Testing (`@Test`, `#expect`) in packages.

</details>
