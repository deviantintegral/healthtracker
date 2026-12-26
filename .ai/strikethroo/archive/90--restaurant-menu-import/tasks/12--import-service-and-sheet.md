---
id: 12
group: "import-ui"
dependencies: [4, 9, 10, 11, 13]
status: "completed"
created: 2026-12-24
skills:
  - swiftui
  - swift-concurrency
complexity_score: 5
execution_profile: "demanding"
---
# Import service and sheet

## Objective
Build the Import Restaurant Menu sheet and the service behind it: take a link or a PDF, read it off the main thread, ask the model about unrecognised headers, and hand the draft to the preview. Modelled on Import Recipe.

## Skills Required
SwiftUI sheets and forms on iOS and macOS, and Swift concurrency (cancellable async work off the main actor).

## Acceptance Criteria
- [x] `RestaurantImportService` in `HealthTracker/RestaurantImport/` has `read(link:)` and `read(pdf:fileName:)`, each returning a `MenuDraft` or throwing one `RestaurantImportError` that wraps `MenuPageError`, `MenuPDFError` and `MenuReadError` and gives each a sentence with a next step. After reading, it asks `MenuHeaderSuggester` about `draft.unrecognisedHeaders` and applies each answer with `applySuggestion` (role source `.modelGuess`); when the model is unavailable the draft is returned as it is and the service reports that the headers weren't read.
- [x] `RestaurantImportSheet` has the phases `input`, `reading`, `failed` and `preview`, like `RecipeImportSheet`: a link field with a `PasteButton` and an Import button, a Choose PDF… button (`fileImporter` for `.pdf`), a cancellable "Reading the menu…" state, a failure state with the message and Try Again, then task 13's preview view. It can be opened already holding a PDF's URL or a link, and then starts reading at once.
- [x] On the Mac the sheet accepts a dropped PDF file or link, and ⌘V pastes a link or a PDF file from the pasteboard.
- [x] Cancel during reading stops the work promptly; `guardsUnsavedChanges` asks "Discard this import?" when a link is typed, a file is chosen, a read is running or the preview is showing, as recipe import does, with a `CancelButton`.
- [x] The sheet can also be opened for an existing restaurant ("Import Newer Menu…" in task 17): the preview's name is then fixed to that restaurant.
- [x] Messages (adjust to the glossary and rules): no nutrition found: "No nutrition table was found. Try the restaurant’s nutrition PDF, or use Scan Food with a screenshot of one food."; no calories column: "The table has no calories column, so it can’t be imported."; the rest come from tasks 10 and 11.
- [x] A unit test in `HealthTrackerTests` drives the service in stub mode: the sample link gives a draft with the sample's foods and a `.modelGuess` role on "Roughage (g)"; the `no-menu` link throws the no-nutrition error; the `.pdf` link gives the same foods through the PDF path.
- [x] Verification: `scripts/mac-vm/run.sh build` passes with no warnings (macOS and iPhone) and `scripts/mac-vm/run.sh macos --changed` runs the new unit test green (exit 75: say so).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- App code can't be built in the Linux VM. Build and test on a Mac VM (`scripts/mac-vm/run.sh`, `docs/mac-vm.md`); exit 75 means no VM was available: say so and let CI check it. Never claim unbuilt code works.
- SwiftUI plus Apple frameworks only. Mac rules: every feature has a menu command with a shortcut, works with undo and in several windows. A view whose toolbar button presents a sheet reads the presentation state in its body (`.observes(sheet == nil)`, issue #34).
- User edits go through `ModelContext.edit(undoManager:_:)`; never set `ModelContext.undoManager`.
- The glossary says "food", never "item" or "product", in anything a person reads.
- Read `HealthTracker/RecipeImport/RecipeImportSheet.swift` and `RecipeImportService.swift` first and mirror their structure, state handling, accessibility identifiers style and wording.
- Reading runs off the main actor; the WebKit loader is main-actor and awaits. The draft is a value handed to the preview as state.

## Input Dependencies
Task 4 (`MenuImportReader`, `MenuDraft`), task 9 (`MenuHeaderSuggester`), tasks 10 and 11 (extractors, samples), task 13 (the preview view).

## Output Artifacts
`RestaurantImportService`, `RestaurantImportSheet`, for tasks 14, 17 and 18.

## Implementation Notes
<details>

Read `CLAUDE.md` first; its rules bind this task. Plan: `.ai/strikethroo/plans/90--restaurant-menu-import/plan-90--restaurant-menu-import.md`. UI and spoken text follows `docs/ui-text.md` (curly apostrophes, one … character, Title Case for buttons). CI fails on any build warning.

- Files: `RestaurantImportService.swift`, `RestaurantImportSheet.swift` in `HealthTracker/RestaurantImport/`.
- Sheet title: "Import Restaurant Menu". Footer under the input: "Paste a link to a restaurant’s nutrition page or PDF, or choose a PDF. It’s read on this device."
- A chosen file is security-scoped: start and stop access around reading its data, and read the data once into memory (it is capped at 20 MB by the extractor).
- In stub mode the header suggester uses task 9's stub reader. Find how `RecipeImportService` swaps readers when `LabelScanService.isStubbed` and do the same.
- Give every control an accessibility identifier in the style the recipe import sheet uses; task 18's UI tests rely on them. List them in your report.
- This task doesn't add the sheet to any screen; task 14 does. Add a SwiftUI preview if the codebase's sheets have them.
- The "headers weren't read" notice is shown by the preview (task 13 has a place for it); pass it along with the draft.

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and error conditions in core functionality, integration points and complex validation; do not test framework behaviour, simple CRUD, trivial getters/setters, static configuration or anything that would break immediately if wrong. Combine related scenarios into one test where it reads well; favour critical-path coverage over per-method tests. Use Swift Testing (`@Test`, `#expect`) in packages.

</details>
