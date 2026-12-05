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

The plan was first written and refined autonomously at the user's request, so the approval gate was skipped. The user answered its open questions on 2026-12-04 (rows marked "User"). Each row gives its source.

| Question | Answer |
| --- | --- |
| Is this possible with local AI? | Auto-resolved, from plan 5 and the code. Yes for photos: the same on-device stack as label scanning (Vision `RecognizeDocumentsRequest` OCR, then Foundation Models `SystemLanguageModel` guided generation, in `Packages/LabelScanning`). For web pages, most recipe sites publish a machine-readable schema.org `Recipe` block (JSON-LD) for search engines. Reading it needs no AI at all, and the on-device model is only the fallback for pages without one. See Research Findings. |
| How does web page content get into the app? | User: by pasting a link. A link field in the import sheet with a Paste button (iOS and Mac), plus dropping or pasting a link (⌘V) on the Mac sheet. The app downloads the page itself. No Share extension (see Research Findings). |
| Does fetching the page break the "no SaaS" rule? | Auto-resolved, from the memory note "no SaaS lock-in" and `Config/HealthTracker.xcconfig`. No. The device makes one plain GET request to the page the user chose. No vendor server, account, API key or fee is involved. The macOS sandbox already allows outgoing connections (`ENABLE_OUTGOING_NETWORK_CONNECTIONS = YES`). |
| What does an import produce? | Auto-resolved, from plan 10 and `RecipeEditor.swift`. A pre-filled `RecipeEditor` (name, servings, ingredient rows), never a saved recipe. The user reviews and saves exactly as for a recipe typed in. This mirrors plan 5's rule: AI output only pre-fills a form. |
| How do ingredient lines ("2 cups flour, sifted") become ingredients? | Auto-resolved, from `SpokenFoodMatcher`, `ReferenceCatalogue.search` and `RecipeIngredientDraft(reference:amount:)`. A HealthCore line parser splits quantity, unit and food words. The food words are matched against the user's Foods and the bundled reference foods, and the amount is resolved against the matched food's serving sizes and portions (for example a reference food's "250 mL / 1 cup" portion). Lines that don't match with confidence are left for the user to resolve. |
| Are the recipe's instructions (method), source link or photo stored? | User: an imported recipe keeps its source link and its method text. Nothing else (no photo; plan 18, #90, covers recipe photos). Recipes made by hand can have a method and link too. This adds a schema version, two optional CloudKit-compatible `Food` fields, and an additive backup change (see Stored Method and Source Link). |
| Where do the method and link live? (refinement) | Assumption: two new optional `Food` attributes, `recipeMethod` (plain text) and `recipeSourceURL` (the link as a string), named like `recipeServings` because only recipes use them. Not the existing `Food.notes`: notes are the user's own free text, edited in `FoodForm` and filled in by Merge Duplicates, and the link needs a new column anyway, so reusing notes saves no schema version. Optional with no default follows the CloudKit rules in `SchemaV7`'s comment. A string, not `URL`, keeps the stored value exactly as the editor shows it and maps directly to the backup's JSON string. |
| Which schema version number? (refinement) | Auto-resolved from the cross-plan note: plans 15 and 18 also add a schema version. Whichever plan lands first takes `SchemaV8`. This plan takes the next free number when it is implemented, copying the then-current schema and adding a lightweight stage, as V6 → V7 did. This plan calls it "the new schema version". |
| How is the backup format changed? (refinement) | Auto-resolved from `HealthBackup.swift`'s compatibility rules and plan 18's pattern. `HealthBackup.Food` gets optional `recipeMethod` and `recipeSourceURL`, mapped by `BackupExporter` and `BackupRestorer` and listed in `theBackupCoversEveryStoredProperty`. `currentFormatVersion` stays the same. Older backups restore with neither, and older app versions ignore the new fields. `docs/backup-format.md` describes them. The CSV export has no food columns, so it is unchanged. |
| Where does the method come from? (refinement) | Assumption. Web pages with a recipe block: `recipeInstructions`, which may be a string, a list of strings, `HowToStep`s (`text`) or `HowToSection`s (`name` plus `itemListElement`), flattened to plain text with one step per paragraph and section names as their own lines. Photos and pages without a block: a deterministic HealthCore splitter takes the text under a method heading ("Method", "Instructions", "Directions", "Preparation", "Steps") from the OCR or page text, up to the next known heading ("Notes", "Nutrition", "Comments", "Reviews") or a fixed character cap. The model still reads only title, yield and ingredients. This keeps its prompt and output inside the context budget and the method verbatim. When no heading is found the method stays empty, and the editor notice says so. |
| What is the source link of an import? (refinement) | Assumption: the link the user imported, after the https upgrade the loader already does, not a redirect target or the block's own `url`. Photo imports have no link. |
| How are the method and link viewed and edited? (refinement) | Assumption, from the code: a recipe is viewed and edited only in `RecipeEditor` (`FoodsView` opens it for both new and existing recipes), so both appear there for every recipe, imported or not. A "Method" section with a multi-line `TextField(axis: .vertical)`, as `FoodForm` does for Notes, and a "Source" section with a link field (URL keyboard, no autocapitalisation or autocorrection) and an "Open Link" `Link` row shown when the field holds a valid link, as `ReferenceFoods`' Data Source section does. They go after Nutrition so the long method doesn't push the nutrition total down. `FoodForm` for plain foods doesn't show them. |
| What counts as a valid typed link? (refinement) | Assumption: a HealthCore helper, shared with the page loader, trims the text, adds `https://` when there is no scheme, and accepts only http and https links with a host. An empty field stores nothing. Anything else shows "Enter a web link, such as https://example.com/recipe." under the field and disables Save, like the editor's other validation footers. The app never downloads a stored link on its own; Open Link hands it to the browser. |
| How do the new fields save and undo? (refinement) | Auto-resolved from `RecipeStore.save` and `UndoableModels`. `RecipeStore.save` gains `method` and `sourceURL` parameters and writes them in the same change as the rest of the recipe, so one undo reverts them. `UndoableModels` captures both with the rest of a `Food`, so undoing a delete restores them. Blank method text stores `nil`. |
| What does Merge Duplicates do with them? (refinement) | Assumption, following `DuplicateFoods`' handling of notes: when the kept recipe has no method or link and a merged one does, it fills them from that donor and lists the fill in the merge summary, so merging never silently drops a method. |
| Does the site's own nutrition panel, if any, get used? | Assumption: no. The app calculates nutrition from ingredients (plan 10). Showing the site's figure for comparison is not requested. |
| What happens when Apple Intelligence is unavailable? | Assumption, following plan 5's fallback pattern. Web pages with a recipe block import fully. For photos and pages without a block, the deterministic parser runs over the OCR or page text, keeping lines that look like ingredients (they start with a quantity), and a notice explains why the result may be partial. |
| Backwards compatibility? | Auto-resolved: additive only, as the user's answer requires. A lightweight migration gives existing recipes no method and no link. Older backups restore without them. No other stored data changes. |
| Where does the new model code live? | Assumption: in `Packages/LabelScanning`, next to the label reader, so it shares `DocumentReader`, `ModelSelection` (tiers, availability, `PromptBudget`) and the stubbing seams. The package keeps its name. Renaming it is churn the work order doesn't ask for. |
| Where does the page download live? | Assumption: in the app target, not in `LabelScanning`. Plan 5's self-validation greps `Packages/LabelScanning` for `URLSession` to prove scanning never touches the network, and that check stays true. |
| How many photos can one import use? | Assumption: one or more (a cookbook often puts ingredients and method on facing pages). Their OCR text is joined in the order shown. The model reads only the title, yield and ingredient list, and the method is split out of the OCR text without the model, so the method doesn't need to fit the model's context. |
| How do UI tests drive the import without a model or network? (refinement) | Auto-resolved, from `LabelScanService.stubArgument`. The existing `-stub-label-scanner` launch argument also stubs the recipe reader and the page loader, so there is one stub mode for all on-device AI and UI tests need no new argument. |
| What happens to lines the model says it was unsure of? (refinement) | Assumption, following plan 5's `modelUncertain` flag. They are kept, but always left unresolved so the user checks them, even when a food would match. |
| Which region do reference food matches prefer? (refinement) | Auto-resolved, from `IngredientPicker`, which passes the device region to `ReferenceCatalogue.search`. The import does the same. |
| Where are the entry points? | Assumption, following the existing "New Food from Photos…" pattern in `NewItemCommands.swift` and `FoodsView.swift`. File > Import Recipe… (⌥⇧⌘N, free today) and an "Import Recipe" item next to New Recipe in the Foods toolbar. |

## Research Findings (2026-12-04)

- **On-device AI is enough for photos.** Plan 5 already ships this stack: `FoundationModelLabelReader` sends OCR text plus downscaled images to `SystemLanguageModel` with a `@Generable` output type, with a transcribe-then-generate fallback and a `PromptBudget` that keeps prompts inside the on-device context (8,192 tokens in Apple's example). A recipe import needs less than a label: a title, a yield and a list of ingredient lines as printed. The method is kept but is not sent through the model (see Plan Clarifications). Whether guided generation accepts image attachments is still unverified on a device (the comment in `FoundationModelLabelReader.swift` says so), and this plan reuses the same fallback.
- **Most recipe web pages don't need AI.** Recipe sites embed a schema.org `Recipe` object (`name`, `recipeYield`, `recipeIngredient` as strings, and `recipeInstructions`) in a `<script type="application/ld+json">` block, because search engines use it for recipe results. It can be found and decoded with Foundation's `JSONSerialization`, which runs on Linux, so it is fully testable in HealthCore. The block may sit inside an `@graph` array or a list, and `recipeYield` may be a number, a string or a list. Assumption, not measured: most recipe sites the user visits have one. Pages without one fall back to stripped page text and the on-device model.
- **Getting a link into the app.** A pasted link needs no new targets, entitlements or signing. A Share extension is the smoothest way to send a page from Safari, but:
  - it runs in a separate process and needs an App Group to hand the result to the app's store. Whether a free personal team can use App Groups is unconfirmed ([Apple forums 738054](https://developer.apple.com/forums/thread/738054), [configuring app groups](https://developer.apple.com/documentation/xcode/configuring-app-groups)). CLAUDE.md says there is no paid account.
  - developers report that on iOS 26 a Share extension can't open its containing app ([Apple forums 839811](https://developer.apple.com/forums/thread/839811), [776488](https://developer.apple.com/forums/thread/776488)).
  - no App Intents route is confirmed to receive a link from the share sheet ([Apple forums 809924](https://developer.apple.com/forums/thread/809924)).

  So this plan uses a link field, as the user chose.
- **Matching ingredients is solved in pieces already.** `SpokenFoodMatcher` (plan 13) ranks the user's Foods for a phrase, parses quantities and unit words, and resolves an amount against a food's serving sizes (`SpokenFoodMatcher.amount`). `ReferenceCatalogue.search` (plan 11) finds bundled foods, whose `portions` include household measures from CNF and USDA. `RecipeIngredientDraft(reference:amount:)` (plan 10) already copies a reference food into the user's Foods when the recipe is saved.

## Executive Summary

This plan lets the user start a recipe from a recipe web page or from photos of a recipe, instead of adding each ingredient by hand. They paste a link, or take or pick photos. The app pulls out the recipe's name, how many servings it makes and its ingredient lines, matches each line to one of their Foods or a bundled reference food with an amount, and opens the existing recipe editor already filled in. The recipe's method and, for a web page, its link come along too, so the user can cook from the saved recipe and go back to the page. Nothing is saved until the user has reviewed it. Lines the app couldn't match stay in the editor as "Choose a food" rows that the user resolves or removes.

Everything runs on the device. Web pages are read from their schema.org recipe block with no AI. When a page has no block, and for photos, the plan reuses plan 5's pipeline: Vision OCR and the on-device Foundation Models model, behind the same model selection, context budget and fallbacks. The parts that matter for accuracy (the recipe block reader, page text cleanup, ingredient line parsing, yield parsing and food matching) are deterministic Swift in HealthCore, tested on Linux. The only network use is one download of the page the user chose. There is no server, account or fee.

An imported recipe is an ordinary recipe built from `RecipeIngredientDraft`s, so recalculation and logging work unchanged. Keeping the method and link adds two optional recipe fields: a new SwiftData schema version with a lightweight migration, two optional backup fields, and Method and Source sections in the recipe editor. Recipes typed in by hand can use them too.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Recipes are built one ingredient at a time in `RecipeEditor` | A recipe can be imported from a link or photos into a pre-filled `RecipeEditor` | Typing a 12-ingredient recipe is slow |
| No way to bring web content into the app | A link field (with Paste) in an import sheet. On the Mac, links can also be dropped or pasted | The issue asks how web content gets in |
| On-device AI only reads nutrition labels | The same pipeline also reads a recipe's title, yield and ingredient lines from photos or page text | Reuse proven, private infrastructure |
| `RecipeEditor` rows always have a food | Rows can also be unresolved import lines, shown with their original text and a Choose Food action. Save stays disabled until each is resolved or removed | Never guess silently; the user stays in control |
| A recipe stores only what nutrition needs (name, servings, cooked weight, ingredients) | A recipe can also keep its method and a source link, viewed and edited in `RecipeEditor` and opened in the browser | User's answer: imports keep both, and hand-made recipes can have them |
| Ingredient text parsing exists only for Siri phrases | HealthCore parses written ingredient lines (fractions, ranges, units, notes after commas) and recipe yields | Deterministic, Linux-tested accuracy |

### Background

- Builds on plan 5 (label scanning: `Packages/LabelScanning`, `HealthTracker/Scanning/`), plan 10 (recipes: `RecipeStore`, `RecipeIngredientDraft`, `RecipeEditor`, `IngredientPicker`), plan 11 (reference foods: `ReferenceCatalogue`, `ReferenceFoodStore`) and plan 13 (`SpokenFoodMatcher`, `SpokenText`).
- `RecipeStore.save` is the only way to write recipes. An import must go through it via the editor, never directly.
- Plan 5's rules carry over: AI output is never saved without review, photos are never stored by the import, and the stubbed pipeline (`-stub-label-scanner`) drives UI tests on CI, which has no Apple Intelligence.
- CI and the Linux VM can't run the model. Device accuracy is unverified until the user tries real recipes.
- No new dependencies, no paid account features, no new targets or entitlements. One additive schema version, which plans 15 and 18 also need: whichever lands first takes `SchemaV8`, and this plan takes the next free number.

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
    Method[Method: recipeInstructions<br/>or text under a method heading]
    Match[Ingredient matcher<br/>user Foods + reference foods]
  end
  subgraph LS["LabelScanning (Apple-only)"]
    OCR[Vision OCR]
    RR[Recipe reader<br/>Foundation Models, on-device]
  end
  Editor[RecipeEditor, pre-filled<br/>unresolved rows, Method, Source]
  Store[(RecipeStore.save<br/>+ method and link, new schema version)]

  Link --> Fetch --> LD
  LD -- block found --> Lines
  LD -- no block --> Text --> RR
  Photos --> OCR --> RR
  RR -- model unavailable --> Lines
  RR --> Lines --> Match --> Editor -->|user saves| Store
  LD --> Method
  Text --> Method
  OCR --> Method
  Method --> Editor
```

### Imported Recipe Draft (HealthCore)

**Objective**: One plain value type that every source produces, so the rest of the flow doesn't care where a recipe came from.

- An imported recipe is a name, an optional servings count, the ingredient lines exactly as written, an optional method (plain text), and where it came from: the link (stored with the recipe) or photos (for the editor's notice only). Optional fields stay empty rather than guessed.
- **Recipe block reader**: finds every `application/ld+json` script in the HTML, decodes it, and finds the first object whose `@type` is or includes `Recipe`, looking inside lists and `@graph`. It reads `name`, `recipeYield`, `recipeIngredient` and `recipeInstructions` (flattened as in Plan Clarifications), and decodes HTML entities and strips tags in the strings. Malformed blocks are skipped, not fatal.
- **Method splitter**: takes the text under a method heading from page text or joined OCR text, up to the next known heading or a fixed character cap (see Plan Clarifications). Returns nothing when there is no heading.
- **Page text cleanup**: for pages without a block, drops scripts, styles and navigation markup, keeps the visible text with line breaks. The method splitter runs on the full text. The text for the model is trimmed to the part around an "Ingredients" heading when there is one, so the model's prompt stays small. Fixed character limit, documented next to `PromptBudget`'s.
- **Link helper**: normalises a typed or pasted link (trim, add `https://`, upgrade `http`, require a host) for both the page loader and the editor's Source field.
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

- A recipe reader beside `FoundationModelLabelReader`, with its own `@Generable` output (title, yield as written, ingredient lines as written, and lines it was unsure of). Instructions tell the model to copy lines verbatim, never invent quantities, and skip the method (the method splitter handles it without the model).
- Photos: OCR each with `DocumentReader`. The prompt carries the OCR text plus downscaled photos within the context budget, with the same guided-first, transcribe-then-generate fallback, and text only when no photo fits. Page text: a text-only prompt.
- Model selection, availability reasons and the Private Cloud Compute build flag are shared with label scanning (`ModelTierSelector`, `ScanModel` pattern), not duplicated.
- A recipe import pipeline type in the package mirrors `LabelScanner`: it returns a draft, "unavailable with reason" or "failed". It always returns the OCR or page text as well, so the app can run the method splitter, and, when the model is unavailable or fails, the deterministic parser over lines that look like ingredients.
- No network APIs in the package.

### Page Download (App)

**Objective**: Get the HTML of a page the user chose, safely.

- A small loader in the app target (`HealthTracker/RecipeImport/`), taking the link through HealthCore's link helper, using an ephemeral `URLSession` (no cookies or cache kept), https only (http links are upgraded, and anything else is refused with a message), a timeout and a size cap. It sends a normal browser-like `Accept` header and nothing identifying the user.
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
- The Method section shows the imported method and the Source section the imported link, both editable before saving (see Stored Method and Source Link). The notice says when no method was found, so the user knows to paste one.
- Save stays disabled while unresolved rows remain, with a footer saying why. Cancel discards the import. Saving goes through `RecipeStore.save` as today, so reference foods are copied and the save is one undoable change.

### Stored Method and Source Link (HealthStore, backup, editor)

**Objective**: Keep a recipe's method and source link with the recipe, synced, backed up and editable, for imported and hand-made recipes alike.

- **Schema**: a new schema version, a copy of the then-current one plus two optional `Food` attributes, `recipeMethod: String?` and `recipeSourceURL: String?`, with no defaults and no unique constraints (CloudKit rules). A lightweight stage in `HealthStoreMigrationPlan`. `HealthStoreContainer` and the public type aliases move to it, and the previous version stays frozen. Number: whichever of plans 15, 18 and 19 lands first takes `SchemaV8`; this plan takes the next free number at implementation time.
- **Store**: `RecipeStore.save` takes `method` and `sourceURL` and sets them in the same change (blank method becomes `nil`). `UndoableModels` captures them. `DuplicateFoods` fills them from a donor as it does notes.
- **Backup**: optional `recipeMethod` and `recipeSourceURL` on `HealthBackup.Food`, exported and restored, listed in `theBackupCoversEveryStoredProperty`, described in `docs/backup-format.md`. No `currentFormatVersion` change.
- **Editor**: after Nutrition, a "Method" section (multi-line text field, placeholder "Steps for making this recipe") and a "Source" section (link field plus an "Open Link" row when the link is valid, and the validation footer when it isn't). Shown for every recipe, empty for hand-made ones until the user fills them in. Accessibility identifiers `recipe-method`, `recipe-source` and `recipe-source-open` for UI tests.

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
- **Method splitter pulls in the wrong text** (comments, ads, a second recipe on the page)
    - **Mitigation**: Stop at known headings and a character cap, prefer `recipeInstructions` when there is a block, and show the method in an editable field before saving.
- **Older app versions on another synced device** don't know the new fields.
    - **Mitigation**: The fields are optional and additive, like V6 → V7's `referenceID`. Older versions ignore them and older backups restore without them. Migration and backup tests cover both directions this app controls.
</details>

<details>
<summary>Implementation Risks</summary>

- **Overlap with other plans editing `RecipeEditor` and the Foods toolbar** (plans 17, 18, 23, 31)
    - **Mitigation**: Keep editor changes additive (an optional starting draft, an unresolved row type, and the Method and Source sections). Rebase onto whichever lands first. See Notes.
- **Schema version clash with plans 15 and 18**, which also add a version and (plan 18) also add parameters to `RecipeStore.save`.
    - **Mitigation**: Take the next free number at implementation time. If another plan's version merges first, rebase, copy its schema as the base, and chain the stage after its stage. Never edit a version that has shipped on `main`.
- **No inference on CI or Linux**
    - **Mitigation**: Stub the reader and loader by launch argument for UI tests, cover the deterministic parts on Linux, and report device behaviour as unverified.
- **Network flakiness in tests**
    - **Mitigation**: No test uses the network. HTML fixtures are committed under HealthCore's test `Fixtures` and written by hand, modelled on the structure of real recipe pages. The repository is public, so no copied third-party page content is committed.
</details>

## Success Criteria

### Primary Success Criteria

1. HealthCore tests pass on Linux for the recipe block reader (plain object, list, `@graph`, `@type` as list, entity-encoded strings, malformed blocks, `recipeInstructions` as a string, strings, `HowToStep`s and `HowToSection`s), page text cleanup, the method splitter (heading found, next heading, cap, no heading), the link helper (no scheme, http upgrade, non-web schemes refused, blank), the yield parser and the ingredient line parser (fractions, unicode fractions, ranges, decimal commas, metric-in-parentheses, notes, section headers). Backup tests cover the new fields: a round trip keeps them, a backup without them restores with neither, and `theBackupCoversEveryStoredProperty` lists them.
2. HealthCore matcher tests cover automatic resolution, ambiguous matches left unresolved, reference-food matches with named portions, and volumes left unresolved without a portion.
3. LabelScanning tests pass on CI with a stubbed model: the recipe pipeline returns a draft with its OCR text, reports unavailability with its reason, and returns the OCR text on failure. `Packages/LabelScanning` still contains no `URLSession` or `Network` import.
4. HealthStore tests pass on CI: a store from the previous schema version migrates with every recipe's method and link empty, `RecipeStore.save` stores and clears both in one undoable change, undoing a recipe delete restores them, and Merge Duplicates fills them from a donor.
5. With `-stub-label-scanner`, UI tests on iOS and macOS import from a link and from sample photos, reach a pre-filled editor with one resolved and one unresolved row and a filled Method and Source, resolve the unresolved row through the picker, and save a recipe that appears in Foods with its calculated nutrition. Reopening it shows the same method and link. A hand-made recipe saves a typed method and link, and an invalid link disables Save with its footer.
6. Screenshots, in light and dark mode (iPad through the shared iPad screenshot step added by plan 10), of the Import Recipe sheet (empty, with photos, reading, error), the pre-filled editor with an unresolved row, the editor's Method and Source sections (filled from an import, empty on a new recipe, and with the invalid link footer), and the saved recipe, on iPhone, iPad and Mac, plus numbered step screenshots of the link import flow (XCTest records no video under `xcodebuild test`), are embedded in the PR. Sample data is the bundled stub page's recipe: a realistic name, about eight ingredients, a three-step method and an `https://example.com/…` link. Each screen meets the Demo Readiness checklist.
7. No new dependencies, targets or entitlements. Exactly one new schema version, adding only the two optional `Food` fields.

## Self Validation

1. On Linux, run `swift test` in `Packages/HealthCore` and confirm exit code 0, with the new recipe import test files listed in the output.
2. Run `grep -rnE 'URLSession|import Network' Packages/LabelScanning` and confirm no matches. Run `git diff origin/main --stat -- project.yml HealthTracker/*.entitlements` and confirm no target or entitlement changes. Diff the new schema file against the previous version and confirm the only differences are the version identifier, the doc comment and the two optional `Food` attributes. Confirm `MigrationPlan.swift` lists it with a lightweight stage, and that `HealthBackup.currentFormatVersion` is unchanged.
3. Feed the recipe block reader a real recipe page saved locally (not committed) from a scripted HealthCore test or a `swift run` helper, and confirm the name, yield, every ingredient line and the method come out.
4. Push the branch. Confirm CI passes (including the HealthStore migration, store and backup tests) with `gh run watch`, and inspect failures with `gh run view --log-failed`. Download `ui-media` with `gh run download <run-id> -n ui-media`, look at every screenshot listed in Success Criteria 6, and check each against the Demo Readiness list.
5. Embed the screenshots in the PR per POST_EXECUTION's "Pull Request UI Evidence", then read the body back and confirm every attachment URL returns HTTP 200.
6. If the user's Mac VM (utm-mac-1) has Apple Intelligence, import one real recipe link and one cookbook photo there and record the result in the PR. Otherwise state that on-device model extraction is **unverified**.

## Documentation

Yes:

- **README.md**: a short "Recipe import" section: link and photo import, what runs on-device, that the only network use is downloading the chosen page, that results are always reviewed, and that a recipe keeps its method and source link.
- **docs/backup-format.md**: the two new optional Food fields, absent in files from before them.
- **CLAUDE.md / AGENTS.md**: no change. The existing rules (logic in HealthCore, review before save, no network in LabelScanning) already cover this plan.

## Resource Requirements

### Development Skills

SwiftUI on iOS and macOS, Foundation Models and Vision (as used in plan 5), schema.org Recipe JSON-LD, text parsing, XCUITest.

### Technical Infrastructure

Existing packages only: HealthCore, HealthStore (one new schema version), LabelScanning. `URLSession` (Foundation) in the app target. CI's iOS and macOS runners for UI evidence. Real-device checks on an Apple Intelligence device are optional and manual.

## Integration Strategy

The import produces `RecipeIngredientDraft`s, a method and a link, and opens the existing `RecipeEditor`, so recalculation, reference food copying, Log and Health sync need no change. Saving, undo, merging and backups gain the two new fields.

## Notes

### Ordering With Other Plans

Suggested overall order: plan 28 first; then plans 15, 16, 17, 18, 20, 21, 22, 23, 26 and 27 in any order; then plan 19 (after 20), 25 (after 26), 29 (after 21 and 22), 30 and 31 (after 21); plan 24 last. Separately, plan 15 (at least its #46 part) must land before CloudKit sync is turned on.

- **Lands after:**
  - plan 20 (Mac photo import and cameras), recommended. Recipe photo import reuses plan 20's per-slot import and Mac camera.
  - plan 28 (build warnings CI gate), recommended. Once plan 28's CI gate is in, every later PR must build without warnings.
- **Lands before:** nothing.
- **No required order (whichever lands second rebases):**
  - plan 15 (health sync fixes) and plan 18 (recipe photo and rating): Each adds a SwiftData schema version: the first to land takes V8 and the others take the next free number.
  - plan 17 (stale recipe ingredients) and plan 18 (recipe photo and rating) and plan 31 (Foods and Weight inspectors): The recipe editor and the Foods list; if plan 17 or 18 lands before plan 31, the Foods inspector shows what it adds, otherwise plan 31 adds it.

- **Overlaps and ordering with other plans in this batch**
  - **Plan 20 (mac-photo-import-cameras, #80/#81)** fixes photo import on the Mac and adds Mac cameras in `CaptureSheet`/`ImageImport`. This plan's photo input reuses those helpers. Recommended order: plan 20 first, then this plan reuses its fixed import and camera code.
  - **Plans 17 (recipe-stale-ingredients, #74) and 18 (recipe-photo-rating, #90)** also change `RecipeEditor`. Plan 18 may add a recipe photo, and a later follow-up could keep an imported photo as that photo. Not in this plan. Plan 18 also adds a schema version and parameters to `RecipeStore.save`; see the schema clash risk.
  - **Plan 15 (health-sync-fixes)** also adds a schema version (device-local `HealthSyncState` only). Same rule: the first to land takes `SchemaV8`.
  - **Plans 21 and 31 (inspector pane; Foods and Weight inspectors)** may move editors into a Mac inspector, and **plan 23 (add-food-dialog, #86)** may change the Foods add actions. The new toolbar item and menu command follow whatever those plans settle on.
  - **Plan 12 (PR #67, logging reminders)**: no overlap.
- **Follow-ups not in scope**: a Share extension or share-sheet route (the user chose the link field), keeping the import's photos, structured method steps or method formatting, showing the method outside the recipe editor, comparing with the site's nutrition panel, and loading JavaScript-only pages in a web view.

### Change Log

- 2026-12-04: Created (st-create-plan) autonomously.
- 2026-12-04: Refinement (st-refine-plan, autonomous clarification). Settled the UI test stub (reuse `-stub-label-scanner`), the handling of lines the model was unsure of, the reference food region, and `IngredientPicker`'s new starting search. Made test fixtures hand-written because the repository is public, and named the iPad screenshot route. Checked that ⌥⇧⌘N is free in `NewItemCommands`. The user was unavailable and had authorized subagent operation, so the approval gate was skipped and open decisions are marked "Open — needs user" with recommended defaults.
- 2026-12-04: Applied the user's answers (st-refine-plan). Link entry is by pasting, as recommended. Changed from the default: recipes now keep their method and source link, so the plan adds a schema version (number decided at implementation time, after plans 15 and 18), two optional `Food` fields, optional backup fields, `RecipeStore.save` parameters, undo and merge support, a method splitter and link helper in HealthCore, `recipeInstructions` reading, and Method and Source sections in `RecipeEditor` for every recipe. Updated the summary, architecture, risks, success criteria, Self Validation, UI evidence and documentation to match. Recorded the new decisions as assumptions.
- 2026-12-04: Plan 21 was split into plans 21, 29, 30 and 31 (PR #126); references to plan 21 now point at the plan that holds that work.
- 2026-12-04: Added an "Ordering With Other Plans" section listing which plans this one lands before and after, from one dependency graph shared by plans 15 to 31.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 1: HealthCore recipe import parsing] --> 002[Task 2: Ingredient matcher]
    001 --> 004[Task 4: LabelScanning recipe reader]
    002 --> 005[Task 5: Import sheet, loader, entry points]
    004 --> 005
    003[Task 3: Store method and source link] --> 006[Task 6: Editor review, Method and Source]
    005 --> 006
    006 --> 007[Task 7: UI tests, screenshots, README]
```

### ✅ Phase 1: Foundations
**Parallel Tasks:**
- ✔️ Task 1: HealthCore recipe import parsing
- ✔️ Task 3: Store a recipe's method and source link

### ✅ Phase 2: Matching and model reading
**Parallel Tasks:**
- ✔️ Task 2: HealthCore ingredient matcher (depends on: 1)
- ✔️ Task 4: Recipe reader and import pipeline in LabelScanning (depends on: 1)

### ✅ Phase 3: Import flow
**Parallel Tasks:**
- Task 5: Import Recipe sheet, page loader and entry points (depends on: 2, 4)

### ✅ Phase 4: Editor review
**Parallel Tasks:**
- Task 6: Editor review, Method and Source sections (depends on: 3, 5)

### ✅ Phase 5: UI evidence and docs
**Parallel Tasks:**
- Task 7: UI tests, screenshots and README (depends on: 6)

### Post-phase Actions

### Execution Summary
- Total Phases: 5
- Total Tasks: 7


## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-05

### Results
Recipe import from a pasted link or photos, on iPhone, iPad and Mac (PR #144):
- **HealthCore** (Linux-tested), all Foundation-only: schema.org Recipe block reader, page text cleanup, method splitter, link and yield helpers, ingredient line parser, and the ingredient matcher.
- **SchemaV11** (renumbered from V9, then V10, after plans 32 and 18 took them): adds `Food.recipeMethod` and `Food.recipeSourceURL` with a lightweight V10→V11 stage. Both fields go through undo, Merge Duplicates and the backup.
- **LabelScanning**: a Foundation Models recipe reader and `RecipeScanner` behind `ScanModel`. They make no network calls.
- **App**:
  - Import Recipe… (Foods toolbar; File menu ⌥⇧⌘N on the Mac).
  - A page download over an ephemeral, https-only session with a 5 MB cap.
  - Photo input reusing plan 20's per-slot import and Mac camera.
  - Review in the recipe editor. Unmatched lines block Save until the user chooses a food or removes them.
  - Method and Source sections in the editor.
- **UI tests**: `RecipeImportTests` (4) on macOS, iOS and iPad CI, with screenshots. README "Recipe import" and `docs/backup-format.md` are updated.

### Noteworthy Events
- The task 3 store work ran in a parallel worktree subagent and was merged back.
- Compile and isolation fixes:
  - main-actor isolation on the sample drawing and on the stub flag (`isStubbed` is now `nonisolated`);
  - missing HealthStore and SwiftData imports in new app files.
- An iPhone UI test failed because a resolved row was off-screen. Fixed with `scroll(to:in:)`.
- The three `ModelContext` warnings in FoodForm, MealForm and WeightForm predate this plan (seen in baseline VM logs). I left them alone.
- Self Validation 3: a real BBC Good Food recipe page (saved to /tmp, not committed) gave the right name, yield (4), all 10 ingredient lines and the method.
- Code review gate JSON line (verbatim):

```
{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code stopped the shell command because it writes a file in the workspace, and that needs your approval.\n\nThe command was:\n\n```bash\nprintf 'strikethroo-readiness:e478cd1d-752b-4b6c-b90c-9c227ff10ff1\\n' > strikethroo-readiness.txt\n```\n\nThat writes the exact text with a single trailing newline. I didn't try another way to write the file, since that would just get around the approval check. If you approve the command, or add a Bash permission that allows writes in this workspace, I'll run it again and check the file's bytes. (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code stopped the shell command because it writes a file in the workspace, and that needs your approval. The command was: ```bash printf 'strikethroo-readiness:e478cd1d-752b-4b6c-b90c-9c227ff10ff1\\n' > strikethroo-readiness.txt ``` That writes the exact text with a single trailing newline. I didn't try another way to write the file, since that would just get around the approval check. If you approve the command, or add a Bash permission that allows writes in this workspace, I'll run it again and check the file's bytes. (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}
```

- The gate skipped (no harness passed the readiness check), so an independent general-purpose subagent reviewed `git diff origin/main...HEAD`.
- Findings acted on, in commit "fix(recipes): address review findings":
  1. A CRLF index overrun in `RecipePageText.modelText`.
  2. "1,000 g" parsed as 1 g.
  3. A bare count resolving against a weighed serving.
  4. The model being called with nothing to read, which would invent a recipe.
  5. Uncertain-only lines from the model being dropped.
  6. HTML parsing on the main actor.
  7. `<meta charset>` being ignored.
- Ignored:
  - 8, redirect hardening: App Transport Security already blocks redirects to http, and URLSession caps redirect loops.
  - 9, a notice for dropped header-like lines: low value, and lines are dropped only when they have no food words or are section headers.

### Necessary follow-ups
- On-device model extraction (Apple Intelligence) is unverified. The VM and CI can't run it.
- Real pages that build their recipe with JavaScript are only read as far as their static HTML.
- `SpokenText` singularises "cookies" to "cooky". It's a pre-existing rule that affects matching for "-ies" words.
