---
id: 19
summary: "Import a recipe from a web page link or from photos, on-device, into a pre-filled recipe editor that the user reviews before saving"
created: 2026-12-04
---

# Plan: Recipe Import from Web Pages and Photos

## Original Work Order

> **#89: Support local extraction of recipes from pictures or websites**
>
> Is this possible with local AI? How do we get web page content into the app easily?
>
> Photos should be fine, just like recipe labels.

## Plan Clarifications

The user was not available. This plan was written and refined autonomously at their request, so the approval gate was skipped. Each row gives its source. "Open — needs user" rows are decisions only the user can make. The plan follows the recommended default until they answer.

| Question | Answer |
| --- | --- |
| Is this possible with local AI? | Auto-resolved, from plan 5 and the code. Yes for photos: the same on-device stack as label scanning (Vision `RecognizeDocumentsRequest` OCR, then Foundation Models `SystemLanguageModel` guided generation, in `Packages/LabelScanning`). For web pages, most recipe sites publish a machine-readable schema.org `Recipe` block (JSON-LD) for search engines. Reading it needs no AI at all, and the on-device model is only the fallback for pages without one. See Research Findings. |
| How does web page content get into the app? | **Open — needs user**: recommended default is a link field in the import sheet with a Paste button (iOS and Mac), plus dropping or pasting a link (⌘V) on the Mac sheet. The app downloads the page itself. A Share extension is left out of this plan (see Research Findings: it needs an App Group to hand data to the app, and App Group support on a free personal team is unconfirmed). |
| Does fetching the page break the "no SaaS" rule? | Auto-resolved, from the memory note "no SaaS lock-in" and `Config/HealthTracker.xcconfig`. No. The device makes one plain GET request to the page the user chose. No vendor server, account, API key or fee is involved. The macOS sandbox already allows outgoing connections (`ENABLE_OUTGOING_NETWORK_CONNECTIONS = YES`). |
| What does an import produce? | Auto-resolved, from plan 10 and `RecipeEditor.swift`. A pre-filled `RecipeEditor` (name, servings, ingredient rows), never a saved recipe. The user reviews and saves exactly as for a recipe typed in. This mirrors plan 5's rule: AI output only pre-fills a form. |
| How do ingredient lines ("2 cups flour, sifted") become ingredients? | Auto-resolved, from `SpokenFoodMatcher`, `ReferenceCatalogue.search` and `RecipeIngredientDraft(reference:amount:)`. A HealthCore line parser splits quantity, unit and food words. The food words are matched against the user's Foods and the bundled reference foods, and the amount is resolved against the matched food's serving sizes and portions (for example a reference food's "250 mL / 1 cup" portion). Lines that don't match with confidence are left for the user to resolve. |
| Are the recipe's instructions (method), source link or photo stored? | **Open — needs user**: recommended default is no. The recipe model holds only what nutrition needs (plan 10), so this plan adds no schema change. A source link or method text would need a new schema version and backup format change. Plan 18 (#90) covers recipe photos. |
| Does the site's own nutrition panel, if any, get used? | Assumption: no. The app calculates nutrition from ingredients (plan 10). Showing the site's figure for comparison is not requested. |
| What happens when Apple Intelligence is unavailable? | Assumption, following plan 5's fallback pattern. Web pages with a recipe block import fully. For photos and pages without a block, the deterministic parser runs over the OCR or page text, keeping lines that look like ingredients (they start with a quantity), and a notice explains why the result may be partial. |
| Backwards compatibility? | Auto-resolved: none needed. No SwiftData schema, backup format or stored data changes. |
| Where does the new model code live? | Assumption: in `Packages/LabelScanning`, next to the label reader, so it shares `DocumentReader`, `ModelSelection` (tiers, availability, `PromptBudget`) and the stubbing seams. The package keeps its name. Renaming it is churn the work order doesn't ask for. |
| Where does the page download live? | Assumption: in the app target, not in `LabelScanning`. Plan 5's self-validation greps `Packages/LabelScanning` for `URLSession` to prove scanning never touches the network, and that check stays true. |
| How many photos can one import use? | Assumption: one or more (a cookbook often puts ingredients and method on facing pages). Only the title, yield and ingredient list are read, so the method doesn't need to fit the model's context. |
| How do UI tests drive the import without a model or network? (refinement) | Auto-resolved, from `LabelScanService.stubArgument`. The existing `-stub-label-scanner` launch argument also stubs the recipe reader and the page loader, so there is one stub mode for all on-device AI and UI tests need no new argument. |
| What happens to lines the model says it was unsure of? (refinement) | Assumption, following plan 5's `modelUncertain` flag. They are kept, but always left unresolved so the user checks them, even when a food would match. |
| Which region do reference food matches prefer? (refinement) | Auto-resolved, from `IngredientPicker`, which passes the device region to `ReferenceCatalogue.search`. The import does the same. |
| Where are the entry points? | Assumption, following the existing "New Food from Photos…" pattern in `NewItemCommands.swift` and `FoodsView.swift`. File > Import Recipe… (⌥⇧⌘N, free today) and an "Import Recipe" item next to New Recipe in the Foods toolbar. |

## Research Findings (2026-12-04)

- **On-device AI is enough for photos.** Plan 5 already ships this stack: `FoundationModelLabelReader` sends OCR text plus downscaled images to `SystemLanguageModel` with a `@Generable` output type, with a transcribe-then-generate fallback and a `PromptBudget` that keeps prompts inside the on-device context (8,192 tokens in Apple's example). A recipe import needs less than a label: a title, a yield and a list of ingredient lines as printed. The method can be ignored. Whether guided generation accepts image attachments is still unverified on a device (the comment in `FoundationModelLabelReader.swift` says so), and this plan reuses the same fallback.
- **Most recipe web pages don't need AI.** Recipe sites embed a schema.org `Recipe` object (`name`, `recipeYield`, `recipeIngredient` as strings) in a `<script type="application/ld+json">` block, because search engines use it for recipe results. It can be found and decoded with Foundation's `JSONSerialization`, which runs on Linux, so it is fully testable in HealthCore. The block may sit inside an `@graph` array or a list, and `recipeYield` may be a number, a string or a list. Assumption, not measured: most recipe sites the user visits have one. Pages without one fall back to stripped page text and the on-device model.
- **Getting a link into the app.** A pasted link needs no new targets, entitlements or signing. A Share extension is the smoothest way to send a page from Safari, but:
  - it runs in a separate process and needs an App Group to hand the result to the app's store. Whether a free personal team can use App Groups is unconfirmed ([Apple forums 738054](https://developer.apple.com/forums/thread/738054), [configuring app groups](https://developer.apple.com/documentation/xcode/configuring-app-groups)). CLAUDE.md says there is no paid account.
  - developers report that on iOS 26 a Share extension can't open its containing app ([Apple forums 839811](https://developer.apple.com/forums/thread/839811), [776488](https://developer.apple.com/forums/thread/776488)).
  - no App Intents route is confirmed to receive a link from the share sheet ([Apple forums 809924](https://developer.apple.com/forums/thread/809924)).

  So this plan uses a link field, and a Share extension is a follow-up for when the user decides.
- **Matching ingredients is solved in pieces already.** `SpokenFoodMatcher` (plan 13) ranks the user's Foods for a phrase, parses quantities and unit words, and resolves an amount against a food's serving sizes (`SpokenFoodMatcher.amount`). `ReferenceCatalogue.search` (plan 11) finds bundled foods, whose `portions` include household measures from CNF and USDA. `RecipeIngredientDraft(reference:amount:)` (plan 10) already copies a reference food into the user's Foods when the recipe is saved.

## Executive Summary

This plan lets the user start a recipe from a recipe web page or from photos of a recipe, instead of adding each ingredient by hand. They paste a link, or take or pick photos. The app pulls out the recipe's name, how many servings it makes and its ingredient lines, matches each line to one of their Foods or a bundled reference food with an amount, and opens the existing recipe editor already filled in. Nothing is saved until the user has reviewed it. Lines the app couldn't match stay in the editor as "Choose a food" rows that the user resolves or removes.

Everything runs on the device. Web pages are read from their schema.org recipe block with no AI. When a page has no block, and for photos, the plan reuses plan 5's pipeline: Vision OCR and the on-device Foundation Models model, behind the same model selection, context budget and fallbacks. The parts that matter for accuracy (the recipe block reader, page text cleanup, ingredient line parsing, yield parsing and food matching) are deterministic Swift in HealthCore, tested on Linux. The only network use is one download of the page the user chose. There is no server, account or fee.

No data model changes are needed. An imported recipe is an ordinary recipe built from `RecipeIngredientDraft`s, so saving, recalculation, undo, logging and backups work unchanged.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Recipes are built one ingredient at a time in `RecipeEditor` | A recipe can be imported from a link or photos into a pre-filled `RecipeEditor` | Typing a 12-ingredient recipe is slow |
| No way to bring web content into the app | A link field (with Paste) in an import sheet. On the Mac, links can also be dropped or pasted | The issue asks how web content gets in |
| On-device AI only reads nutrition labels | The same pipeline also reads a recipe's title, yield and ingredient lines from photos or page text | Reuse proven, private infrastructure |
| `RecipeEditor` rows always have a food | Rows can also be unresolved import lines, shown with their original text and a Choose Food action. Save stays disabled until each is resolved or removed | Never guess silently; the user stays in control |
| Ingredient text parsing exists only for Siri phrases | HealthCore parses written ingredient lines (fractions, ranges, units, notes after commas) and recipe yields | Deterministic, Linux-tested accuracy |

### Background

- Builds on plan 5 (label scanning: `Packages/LabelScanning`, `HealthTracker/Scanning/`), plan 10 (recipes: `RecipeStore`, `RecipeIngredientDraft`, `RecipeEditor`, `IngredientPicker`), plan 11 (reference foods: `ReferenceCatalogue`, `ReferenceFoodStore`) and plan 13 (`SpokenFoodMatcher`, `SpokenText`).
- `RecipeStore.save` is the only way to write recipes. An import must go through it via the editor, never directly.
- Plan 5's rules carry over: AI output is never saved without review, photos are never stored by the import, and the stubbed pipeline (`-stub-label-scanner`) drives UI tests on CI, which has no Apple Intelligence.
- CI and the Linux VM can't run the model. Device accuracy is unverified until the user tries real recipes.
- No new dependencies, no paid account features, no new targets or entitlements.

## Architectural Approach

```mermaid
graph LR
  subgraph Input["App: Import Recipe sheet"]
    Link[Link field · Paste · Mac drop/paste]
    Photos[Camera · Photos · Files · Mac drop/paste]
  end
  Fetch[Page download<br/>app target, URLSession]
  subgraph Core["HealthCore (Linux-tested)"]
    LD[Recipe block reader<br/>schema.org JSON-LD]
    Text[Page text cleanup]
    Lines[Ingredient line + yield parser]
    Match[Ingredient matcher<br/>user Foods + reference foods]
  end
  subgraph LS["LabelScanning (Apple-only)"]
    OCR[Vision OCR]
    RR[Recipe reader<br/>Foundation Models, on-device]
  end
  Editor[RecipeEditor, pre-filled<br/>unresolved rows to choose]
  Store[(RecipeStore.save)]

  Link --> Fetch --> LD
  LD -- block found --> Lines
  LD -- no block --> Text --> RR
  Photos --> OCR --> RR
  RR -- model unavailable --> Lines
  RR --> Lines --> Match --> Editor -->|user saves| Store
```

### Imported Recipe Draft (HealthCore)

**Objective**: One plain value type that every source produces, so the rest of the flow doesn't care where a recipe came from.

- An imported recipe is a name, an optional servings count, the ingredient lines exactly as written, and where it came from (link, photos) for the editor's notice. Optional fields stay empty rather than guessed.
- **Recipe block reader**: finds every `application/ld+json` script in the HTML, decodes it, and finds the first object whose `@type` is or includes `Recipe`, looking inside lists and `@graph`. It reads `name`, `recipeYield` and `recipeIngredient`, and decodes HTML entities in the strings. Malformed blocks are skipped, not fatal.
- **Page text cleanup**: for pages without a block, drops scripts, styles and navigation markup, keeps the visible text with line breaks, and trims it to the part around an "Ingredients" heading when there is one, so the model's prompt stays small. Fixed character limit, documented next to `PromptBudget`'s.
- **Yield parser**: "Serves 4", "4 servings", "Makes 12 cookies", "4-6 servings" (uses the lower number, an assumption the editor shows) and a bare number. Anything else leaves servings empty for the user, because `RecipeEditor` already requires it.
- **Ingredient line parser**: splits a line into quantity, unit and food words. It handles integers, decimals (including decimal commas), fractions ("1/2", "1 1/2", "½"), ranges ("2–3", lower number), metric and US units with abbreviations and plurals (g, kg, ml, l, cup, tbsp, tsp, oz, lb, plus can, clove, slice, pinch and similar counted words), parenthesised alternatives ("1 cup (125 g) flour" prefers the metric weight), and notes after a comma ("onion, finely chopped" keeps "onion"). It reuses `SpokenText`'s number words, unit synonyms and `measures` where they fit, extracting shared helpers rather than duplicating them. Section headers ("For the sauce:") and lines with no food words are dropped.

### Ingredient Matching (HealthCore)

**Objective**: Turn each parsed line into a resolved ingredient only when the match is safe, and otherwise hand the user a short list.

- Candidates are the user's Foods (as `SpokenFoodCandidate`s) and the bundled reference foods from `ReferenceCatalogue.search`, preferring the user's own Foods and their copies of reference foods, as `IngredientPicker` already does.
- A line the model marked as unsure is never resolved automatically.
- A line resolves automatically only when, like Siri's rule, there is one best food match and the amount resolves against that food's basis, serving sizes or portions (`SpokenFoodMatcher.amount`-style resolution, including grams, millilitres and named portions like "1 cup"). Volumes with no matching portion are not converted with a guessed density.
- Otherwise the line stays unresolved, carrying its original text, the parsed food words (as the picker's starting search) and the parsed quantity and unit (to pre-fill the amount once a food is chosen).
- The matcher is generic over the food identifier, like `SpokenFoodMatcher`, so it is tested on Linux without SwiftData.

### Recipe Reader (LabelScanning)

**Objective**: Read a recipe's title, yield and ingredient lines from photos or page text with the on-device model.

- A recipe reader beside `FoundationModelLabelReader`, with its own `@Generable` output (title, yield as written, ingredient lines as written, and lines it was unsure of). Instructions tell the model to copy lines verbatim, never invent quantities, and skip the method.
- Photos: OCR each with `DocumentReader`. The prompt carries the OCR text plus downscaled photos within the context budget, with the same guided-first, transcribe-then-generate fallback, and text only when no photo fits. Page text: a text-only prompt.
- Model selection, availability reasons and the Private Cloud Compute build flag are shared with label scanning (`ModelTierSelector`, `ScanModel` pattern), not duplicated.
- A recipe import pipeline type in the package mirrors `LabelScanner`: it returns a draft, "unavailable with reason" or "failed". When the model is unavailable or fails, it returns the OCR or page text so the app can run the deterministic parser over lines that look like ingredients.
- No network APIs in the package.

### Page Download (App)

**Objective**: Get the HTML of a page the user chose, safely.

- A small loader in the app target (`HealthTracker/RecipeImport/`) using an ephemeral `URLSession` (no cookies or cache kept), https only (http links are upgraded, and anything else is refused with a message), a timeout and a size cap. It sends a normal browser-like `Accept` header and nothing identifying the user.
- Errors (offline, not found, not a web page, too large) become plain-language messages in the import sheet, with Try Again.
- Pages that build their content only with JavaScript may have no recipe block or text in the downloaded HTML. That is reported as "No recipe found on this page", not worked around in this plan (see Risks).
- In stub mode (UI tests), the loader returns a bundled sample page instead of using the network.

### Import Sheet and Entry Points (App)

**Objective**: One sheet that takes a link or photos, shows progress, then hands over to the editor.

- **Entry points**: File > Import Recipe… (⌥⇧⌘N) via a new `NewItem` case, and an "Import Recipe" item beside New Recipe in the Foods toolbar (`FoodsView`). The Mac menu item follows `NewItemCommands`' focused-window pattern.
- **Sheet**: two sections, "From a Web Page" (link field, a system Paste button, Import) and "From Photos" (camera on iOS, Photos picker, Choose Files…, and on the Mac drop and paste through the existing `importsImages` modifier and Continuity Camera). Photos are listed as thumbnails with Remove. A progress state ("Reading recipe…") replaces the controls while extraction runs, with Cancel.
- Photo capture reuses `CameraPicker`, `StubCamera` and `ImageImport`. If plan 20 has changed the Mac photo import by then, reuse what it built rather than the code described here.
- **Errors and empty results**: no recipe found, no ingredients found, or a download error each get real copy and a next step (try another link, add photos, or start an empty recipe).

### Editor Review (App)

**Objective**: The user checks and completes the import in the editor they already know.

- `RecipeEditor` gains an optional imported draft as its starting state: name, servings and ingredient drafts are pre-filled. Resolved rows look like normal rows, with a small "matched from '2 cups flour'" caption so the user can check the match.
- Unresolved rows show the original line, a warning icon (not colour alone) and a VoiceOver label. Tapping one opens `IngredientPicker`, which gains an optional starting search (today its `searchText` always starts empty), with the parsed food words, then the amount step pre-filled with the parsed amount when the chosen food can take it. Rows can be deleted as today.
- A notice at the top states the source and, when relevant, that Apple Intelligence was unavailable or that some lines couldn't be read. It reuses the scan notice wording pattern, with Open Settings when Apple Intelligence is off.
- Save stays disabled while unresolved rows remain, with a footer saying why. Cancel discards the import. Saving goes through `RecipeStore.save` as today, so reference foods are copied and the save is one undoable change.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Model accuracy on photos (handwriting, two-column cookbook layouts, glare)**
    - **Mitigation**: Model output is only ingredient lines as written. Parsing and matching are deterministic, and every line is shown for review. Unverified on device until the user tries it.
- **Guided generation with image attachments is still unverified** (plan 5)
    - **Mitigation**: Reuse plan 5's transcribe-then-generate fallback and text-only path.
- **Pages without a recipe block, or built only by JavaScript**
    - **Mitigation**: Fall back to page text and the model. Report "No recipe found" clearly. Loading pages in a web view is left for a follow-up if real pages need it.
- **Wrong automatic matches** (for example "cream" matched to "ice cream")
    - **Mitigation**: Auto-resolve only on a single best match with a resolvable amount, show the original line under every matched row, and test known traps in HealthCore.
- **Volume amounts on per-100 g foods**: "1 cup sugar" has no grams without a density.
    - **Mitigation**: Use the food's named portions when they exist. Otherwise leave the amount for the user. No guessed densities.
</details>

<details>
<summary>Implementation Risks</summary>

- **Overlap with other plans editing `RecipeEditor` and the Foods toolbar** (plans 17, 18, 21, 23)
    - **Mitigation**: Keep editor changes additive (an optional starting draft and an unresolved row type). Rebase onto whichever lands first. See Notes.
- **No inference on CI or Linux**
    - **Mitigation**: Stub the reader and loader by launch argument for UI tests, cover the deterministic parts on Linux, and report device behaviour as unverified.
- **Network flakiness in tests**
    - **Mitigation**: No test uses the network. HTML fixtures are committed under HealthCore's test `Fixtures` and written by hand, modelled on the structure of real recipe pages. The repository is public, so no copied third-party page content is committed.
</details>

## Success Criteria

### Primary Success Criteria

1. HealthCore tests pass on Linux for the recipe block reader (plain object, list, `@graph`, `@type` as list, entity-encoded strings, malformed blocks), page text cleanup, the yield parser and the ingredient line parser (fractions, unicode fractions, ranges, decimal commas, metric-in-parentheses, notes, section headers).
2. HealthCore matcher tests cover automatic resolution, ambiguous matches left unresolved, reference-food matches with named portions, and volumes left unresolved without a portion.
3. LabelScanning tests pass on CI with a stubbed model: the recipe pipeline returns a draft, reports unavailability with its reason, and returns the OCR text on failure. `Packages/LabelScanning` still contains no `URLSession` or `Network` import.
4. With `-stub-label-scanner`, UI tests on iOS and macOS import from a link and from sample photos, reach a pre-filled editor with one resolved and one unresolved row, resolve the unresolved row through the picker, and save a recipe that appears in Foods with its calculated nutrition.
5. Screenshots, in light and dark mode (iPad through the shared iPad screenshot step added by plan 10), of the Import Recipe sheet (empty, with photos, reading, error), the pre-filled editor with an unresolved row, and the saved recipe, on iPhone, iPad and Mac, plus numbered step screenshots of the link import flow (XCTest records no video under `xcodebuild test`), are embedded in the PR. Each screen meets the Demo Readiness checklist.
6. No new dependencies, targets, entitlements or schema versions.

## Self Validation

1. On Linux, run `swift test` in `Packages/HealthCore` and confirm exit code 0, with the new recipe import test files listed in the output.
2. Run `grep -rnE 'URLSession|import Network' Packages/LabelScanning` and confirm no matches. Run `git diff origin/main --stat -- Packages/HealthStore project.yml HealthTracker/*.entitlements` and confirm no schema, target or entitlement changes.
3. Feed the recipe block reader a real recipe page saved locally (not committed) from a scripted HealthCore test or a `swift run` helper, and confirm the name, yield and every ingredient line come out.
4. Push the branch. Confirm CI passes with `gh run watch`, and inspect failures with `gh run view --log-failed`. Download `ui-media` with `gh run download <run-id> -n ui-media`, look at every screenshot listed in Success Criteria 5, and check each against the Demo Readiness list.
5. Embed the screenshots in the PR per POST_EXECUTION's "Pull Request UI Evidence", then read the body back and confirm every attachment URL returns HTTP 200.
6. If the user's Mac VM (utm-mac-1) has Apple Intelligence, import one real recipe link and one cookbook photo there and record the result in the PR. Otherwise state that on-device model extraction is **unverified**.

## Documentation

Yes:

- **README.md**: a short "Recipe import" section: link and photo import, what runs on-device, that the only network use is downloading the chosen page, and that results are always reviewed.
- **CLAUDE.md / AGENTS.md**: no change. The existing rules (logic in HealthCore, review before save, no network in LabelScanning) already cover this plan.

## Resource Requirements

### Development Skills

SwiftUI on iOS and macOS, Foundation Models and Vision (as used in plan 5), schema.org Recipe JSON-LD, text parsing, XCUITest.

### Technical Infrastructure

Existing packages only: HealthCore, HealthStore, LabelScanning. `URLSession` (Foundation) in the app target. CI's iOS and macOS runners for UI evidence. Real-device checks on an Apple Intelligence device are optional and manual.

## Integration Strategy

The import produces `RecipeIngredientDraft`s and opens the existing `RecipeEditor`, so saving, recalculation, reference food copying, undo, Log, Health sync and backups need no change.

## Notes

- **Overlaps and ordering with other plans in this batch**
  - **Plan 20 (mac-photo-import-cameras, #80/#81)** fixes photo import on the Mac and adds Mac cameras in `CaptureSheet`/`ImageImport`. This plan's photo input reuses those helpers. Recommended order: plan 20 first, then this plan reuses its fixed import and camera code.
  - **Plans 17 (recipe-stale-ingredients, #74) and 18 (recipe-photo-rating, #90)** also change `RecipeEditor`. Plan 18 may add a recipe photo, and a later follow-up could keep an imported photo as that photo. Not in this plan.
  - **Plan 21 (inspector-pane)** may move editors into a Mac inspector, and **plan 23 (add-food-dialog, #86)** may change the Foods add actions. The new toolbar item and menu command follow whatever those plans settle on.
  - **Plan 12 (PR #67, logging reminders)**: no overlap.
- **Follow-ups not in scope**: a Share extension or share-sheet route (see the open question), storing the method or source link, comparing with the site's nutrition panel, and loading JavaScript-only pages in a web view.

### Change Log

- 2026-12-04: Created (st-create-plan) autonomously.
- 2026-12-04: Refinement (st-refine-plan, autonomous clarification). Settled the UI test stub (reuse `-stub-label-scanner`), the handling of lines the model was unsure of, the reference food region, and `IngredientPicker`'s new starting search. Made test fixtures hand-written because the repository is public, and named the iPad screenshot route. Checked that ⌥⇧⌘N is free in `NewItemCommands`. The user was unavailable and had authorized subagent operation, so the approval gate was skipped and open decisions are marked "Open — needs user" with recommended defaults.
