---
id: 11
group: "extraction"
dependencies: [1, 4, 10]
status: "completed"
created: 2026-12-24
skills:
  - swift
  - webkit
complexity_score: 5
execution_profile: "demanding"
---
# Web page loader with rendered text

## Objective
Load the link the user pasted in an off-screen WebKit page so its JavaScript runs, and return the rendered text with its positions as a `MenuDocument`; hand a link that turns out to be a PDF to the PDF extractor.

## Skills Required
Swift in the app target with WebKit (page loading and script evaluation), tested in the app's unit test target on macOS.

## Acceptance Criteria
- [x] `MenuPageLoader.load(_ text: String) async throws(MenuPageError) -> MenuDocument` in `HealthTracker/RestaurantImport/`: validates the link with the rules Import Recipe uses (`RecipeLink.parse`, https only), loads it by the route task 1 chose (`WebPage`, or a hidden `WKWebView` through a representable), with a non-persistent data store, and never opens a new window or starts a download.
- [x] It waits for the load to finish and then for the page's text length to stay unchanged for 1.5 seconds, giving up after 30 seconds in total, then makes one script call that returns the visible text runs with their rectangles in document coordinates, plus the page title; the result has `kind: .webPage`, one page, `hints.pageTitle` and `hints.host`.
- [x] Text that isn't displayed (zero-size rectangles, `display: none`, `visibility: hidden`) and the contents of `script`, `style`, `noscript` and `template` elements are left out.
- [x] When the response is a PDF (content type `application/pdf`, or the link's path ends in `.pdf` and the body starts with `%PDF`), the bytes are downloaded with an ephemeral `URLSession` as `RecipePageLoader` does (no cookies, no cache, a 20 MB cap) and passed to `MenuPDFExtractor`, whose errors surface as `.pdf(MenuPDFError)`.
- [x] `MenuPageError` covers an invalid link, offline, timed out, not found, refused with a status, too large and other, each with a message and a next step in the style of `RecipePageError`.
- [x] Stub mode (`LabelScanService.isStubbed`): no network is used. A link containing `no-menu` renders the sample page with no nutrition; one containing `single` renders the single-food sample; one ending in `.pdf` returns a sample PDF; anything else renders the sample menu page. The samples live in `RestaurantImportSamples.swift`, written for HealthTracker like `RecipeImportSamples`, and are rendered through the same WebKit route, so stub mode exercises the real extraction.
- [x] `HealthTrackerTests/MenuPageLoaderTests.swift`: rendering each fixture page (`pages/standard-en.html`, whose table is built by script, `item-single.html`, `item-lists.html`, `no-nutrition.html`) through the loader's rendering path and reading it with `MenuImportReader.read` gives `expected/<name>.json` (or `.noNutritionFound`).
- [x] Verification: `scripts/mac-vm/run.sh build` passes with no warnings and `scripts/mac-vm/run.sh macos --changed` runs the new unit tests green (exit 75: say so, and CI is the check); `grep -rn "import WebKit" Packages` prints nothing.
- [x] Per the plan's "Stage 1 Findings" and "Decisions After Stage 1" (these take precedence over the criteria above where they differ): the loader doesn't wait for `WebPage`'s `finished` event; it runs the load in its own task for errors, polls `isLoading` and the text length, and stops at the time limit. A user script at document start replaces `requestAnimationFrame` with a timer. The page is laid out about 1024 points wide.
- [x] Hidden sections: the first pass reads visible text only. If `MenuImportReader.read` finds no nutrition in it, a second pass un-hides hidden elements that contain nutrition words (energy/calories, fat, sodium, protein and their French names), reads again, and that result is used. A test page whose table sits in a collapsed section (`display: none`) is read by the second pass, and a page with a visible table never triggers it.
- [x] Text clipped to about a pixel for screen readers (a rectangle under 2 points in either dimension, or the usual `clip`/`clip-path` visually-hidden pattern) is left out; a test page that repeats each value in such a span yields each value once.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- App target only: WebKit must not enter any package. UI is SwiftUI; use `WKWebView` only through a representable and only if task 1 found `WebPage` can't render off screen.
- Read `HealthTracker/RecipeImport/RecipePageLoader.swift` for the session settings, the stub pattern and the error wording, and `Packages/HealthCore/Sources/HealthCore/RecipeImport/ImportedRecipe.swift` for `RecipeLink`.
- The loader makes one request for the page the user chose and whatever that page itself loads. Nothing identifying the user is added. No request is made for anything the user didn't ask for.
- Swift 6 concurrency: WebKit types are main-actor; keep the wait loop cancellable (the sheet's Cancel must stop it promptly).

## Input Dependencies
Task 1 (the chosen web route), task 4 (`MenuImportReader`), task 10 (`MenuPDFExtractor`, the fixtures resource and its test helper).

## Output Artifacts
`MenuPageLoader`, `MenuPageError`, `RestaurantImportSamples`, for tasks 12, 18 and 19.

## Implementation Notes
<details>

Read `CLAUDE.md` first; its rules bind this task. Plan: `.ai/strikethroo/plans/90--restaurant-menu-import/plan-90--restaurant-menu-import.md`. UI and spoken text follows `docs/ui-text.md` (curly apostrophes, one … character, Title Case for buttons). CI fails on any build warning.

- Script: walk text nodes with a `TreeWalker`; for each non-blank node, use a `Range` over it and `getClientRects()` (one run per rectangle keeps wrapped lines apart), add `window.scrollX/Y`, and return `{text, x, y, width, height}` rounded to one decimal. Return the array as JSON text if the bridge is fussy about nested types.
- Rendering width matters for tables: give the page a desktop-like width (about 1200 points) so tables aren't collapsed into a narrow mobile layout.
- The test's rendering path should load an HTML string (`load(html:baseURL:)` or its equivalent) through the same code that a real link uses after navigation, so the script and the waiting logic are the ones tested.
- The sample PDF for stub mode: draw the sample menu's table with CoreText into a PDF context in `RestaurantImportSamples` (a small helper used only when stubbed), or render the sample page to PDF with WebKit; choose whichever is simpler and reads back correctly through `MenuPDFExtractor`. Don't add a binary resource to the app.
- `RestaurantImportSamples`: the menu page is a shortened Juniper Lane Grill menu (about 14 foods under 3 headings, a serving size column, the usual nutrient columns, one "Roughage (g)" column for the guess path and one food whose calories don't match its fat, carbohydrate and protein, so the preview has a flagged row). Realistic names and values; nothing copied from a real restaurant.
- If HealthCore's rules need a change for real WebKit geometry (text heights and units differ from PDFs), make it there, keep `swift test` green and report it.
- Suggested extra messages: no nutrition found is not this task's error (it comes from `MenuReadError` in task 12).

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and error conditions in core functionality, integration points and complex validation; do not test framework behaviour, simple CRUD, trivial getters/setters, static configuration or anything that would break immediately if wrong. Combine related scenarios into one test where it reads well; favour critical-path coverage over per-method tests. Use Swift Testing (`@Test`, `#expect`) in packages.

</details>
