---
id: 67
summary: "Rank everyday forms of staples (fluid milk, raw apples, cooked rice) first in reference food search, with a curated list in HealthCore plus a processed-qualifier tie-break"
created: 2026-12-16
---

# Plan: Everyday Forms First in Reference Food Search

## Original Work Order

> Finding basics like 'Milk' is hard. The top results are condensed, powders, and the like. You have to search or find Fluid.

(User, 2026-12-16, from the UX review.)

## Plan Clarifications

| Question | Answer |
| --- | --- |
| What approach? | **User:** a small curated "everyday form" list in HealthCore (milk → fluid partly skimmed 2%, and the other staples where the same problem shows: egg, butter, rice, oats, cheese, chicken, bread, yogurt, potato, apple, banana, coffee, tea, orange juice, sugar, flour, each checked against the bundled data), **plus** a general heuristic that ranks processed or unusual qualifiers (condensed, dry, powder, dehydrated, evaporated, canned in syrup, infant formula and so on) below plain forms. |
| Where does the list live? | **User:** code or data in HealthCore's source, keyed by reference ID or normalised query. It never edits the generated `ReferenceFoods.json` or any CNF value. It works in every region (CA, US, GB and elsewhere), keeping today's preference for the region's own source. |
| What does it affect? | **User:** reference food ordering only. The user's own foods still come first (the app lists them above the Reference Foods section, unchanged). |
| Should Siri's `SpokenFoodMatcher` or the watch search share the ranking? | **Coordinator:** no. Neither searches the reference catalogue: Siri matches only the user's library ("Intents never estimate or create Foods"), and the watch searches only the user's foods and recipes on the iPhone (CLAUDE.md, README "Apple Watch"). There's nothing to share. Recipe import's ingredient matching does call `ReferenceCatalogue.search` (limit 20), so it gets the new order for free; its matcher needs a single exact name match whatever the order, so only the 20-result cut can change, which the HealthCore tests cover. |
| When does the curated list apply? | **Coordinator:** only when the whole normalised query equals one of a staple's listed queries ("milk", "orange juice", "eggs"), not on prefixes while typing ("mil"). An exact-word trigger is predictable and can't hijack a longer query such as "milk chocolate". The heuristic covers every other query. Low rework risk: widening the trigger later is a one-line change. |
| How are curated rows ordered between sources? | **Coordinator:** the curated rows form a tier above every other match. Inside it, the region's own source comes first (today's `ReferenceSource.ranking(forRegion:)`), then the others, and each source's rows keep the list's order (milk: 2%, 1%, whole, skim). So a Canadian sees CNF's 2% milk first, a US user USDA's, a UK user CoFID's semi-skimmed, and every region sees the other sources' plain milks next rather than condensed milk. |
| Can a curated ID appear for a query its name doesn't match? | **Coordinator:** no. A curated row is promoted only if it already matches the query by the normal word-prefix rule, so the list can only reorder results, never inject unrelated foods. A test checks every curated ID exists in the bundled catalogue and matches its primary query. |
| Which USDA rows does the list pick when SR Legacy and Foundation both have the food? | **Coordinator:** SR Legacy. Its rows have complete nutrient profiles and household portions ("1 cup", "1 large"); Foundation rows often have neither. |
| Which qualifiers does the heuristic demote? | **Coordinator:** condensed, evaporated, dry, dried, powder, powdered, dehydrated, concentrate, concentrated, infant, formula, syrup, imitation, mix and instant. Not "canned" or "frozen": canned tuna, corn and beans and frozen peas are everyday forms, and the user's list named only "canned in syrup". A qualifier the query itself contains isn't demoted ("dry milk", "instant coffee" still lead with what was asked for). |
| Where does the heuristic sit in the ordering? | **Coordinator:** as a tie-break only: after match quality, the region's source and USDA's dataset order, before the name. Plan 11's contract (better matches first, then the region's own source) and plan 33's source sharing stay intact. |
| Should shorter or plainer names come first on ties? | **Coordinator:** no. A length tie-break would scramble today's alphabetical variety lists (cheeses, apple varieties, breads), which are easier to scan, and the curated list already puts the plain form first for the reported staples. Not deferred: rejected for now. |
| CNF names many staples "Group, food" ("Grains, rice", "Sweets, sugars"), so they rank below dishes. Fix generally? | **Coordinator:** deferred to issue #304. The curated list covers the reported staples (rice, sugar, flour, oats) by ID; a general rule needs its own check against noise. |
| Should this plan also rank the user's own foods in search (UX finding A21: alphabetical today, no header)? | **Coordinator:** no, deferred to issue #305. It's app code in `EntryForm` with UI tests, groups with the other "Faster Add Food" findings, and would overlap plan 68's work on the same screen; this plan stays HealthCore-only. |
| Which form leads for staples with no single everyday form (cheese, chicken, bread)? | **Coordinator** (refinement): the most common plain form in the bundled sources: cheddar for "cheese" (CNF medium cheddar, USDA cheddar, CoFID English Cheddar), skinless breast meat for "chicken" (raw, then roasted), white then whole wheat (wholemeal) bread. Each is one line in the list, so a later preference is cheap to change. |
| Do the bundled "first ten start with the food searched for" checks still hold? | **Auto-resolved** (refinement): not for rice, sugar, flour and oats in Canada, where the curated CNF rows are named "Grains, rice, …" or "Sweets, sugars, …". That check is relaxed to skip curated rows; the rest of the first ten must still start with the query. |
| Is backwards compatibility needed? | **Coordinator:** no. Search order isn't stored anywhere; no schema, backup or data-file change. |

## Executive Summary

Reference food search ranks by match quality, then the region's own source, then name. Every CNF "Milk, …" row matches "milk" equally well, so they tie and fall to alphabetical order: condensed, dry, evaporated, and only then fluid. The same happens for eggs (dried first), apples (canned and dehydrated first), rice (cheese-flavoured mix first; CNF's plain rice is named "Grains, rice, …" and ranks further down), sugar, flour, oats and coffee.

This plan adds two things to HealthCore's `ReferenceCatalogue`. First, a small curated list of everyday forms for about 17 staples, keyed by query and listing reference IDs from all three sources. When the query is exactly one of those staples, its listed rows come first, region's source first. Second, a tie-break that puts names with processed qualifiers (condensed, powder, dehydrated, …) after plain names of the same match quality and source, so queries outside the list also improve.

Nothing else changes: the generated data, nutrient values, the user's own foods above reference foods, the region preference, and the source sharing when the list is full all stay as they are.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| "milk" in Canada starts with condensed, dry and evaporated milk; fluid 2% milk is past 20th | "milk" starts with CNF's fluid 2%, 1%, whole and skim, then USDA's and CoFID's plain milks | The user's report |
| Ties inside a match quality and source sort by name only | Names with processed qualifiers sort after plain names, then by name | Queries outside the curated list improve too |
| CNF's "Grains, rice, white, long-grain, regular, cooked" ranks below "Rice, cheese flavour, dry mix" | Curated staples (rice, sugar, flour, oats) put the plain row first | Same report, other staples |
| No curated knowledge of everyday forms | `EverydayForms` in HealthCore: staples → reference IDs, checked against the bundled data by tests | User decision |
| `BundledCatalogueTests` pins milk's first three as condensed and dry milk | Pins the new order per region for each staple | The old pin documents the bug |

### Background

- `ReferenceCatalogue.search` (Packages/HealthCore/Sources/HealthCore/ReferenceFoods/ReferenceCatalogue.swift) scores quality 0–4 by where the query matches, sorts by quality, source rank, USDA dataset order, then normalised name, and shares places between sources when a quality tier overflows the 50-result limit (plan 33).
- Plan 11 set the ranking contract; plan 33 considered ranking tweaks and recorded the "Group, food" naming problem as a follow-up (now issue #304).
- Plan 68 (running in parallel) changes how portions are stored in the catalogue and may regenerate `ReferenceFoods.json`. This plan doesn't touch decoding, portions or the generator; the catalogue's `Entry` gains only search-side data built from the name. If plan 68 regenerates the file, the IDs this plan lists are the sources' own codes and don't change.
- Checked against the bundled data (region CA unless noted), today's first rows: milk → condensed, dry ×4, evaporated ×3; egg → dried whole egg; apple → canned, dehydrated, dried; rice → cheese-flavoured dry mix, Spanish rice; coffee → espresso, decaffeinated; yogurt → USDA's chocolate yogurt (CNF's "Yogourt (yogurt)" matches only part of its first segment); orange juice → "Juice, Orange-strawberry-banana", canned.

## Architectural Approach

```mermaid
flowchart TD
    Q[Query] --> N[Normalised words]
    N --> M[Match every entry: quality 0-4]
    N --> C{Whole query is a staple in EverydayForms?}
    C -- yes --> T[Listed IDs that matched move to a curated tier above quality 0]
    C -- no --> S
    T --> S[Sort: tier/quality, region's source, list order or dataset order, processed-qualifier flag, name]
    M --> S
    S --> L[Limit 50, sharing places between sources as today]
```

### Curated everyday forms

**Objective**: For the staples users search most, the plain form a person means comes first.

A new HealthCore file next to `ReferenceCatalogue` (Foundation-only) holds the list: each staple has its queries (the word and, where its rows still match, its plural or a spelling variant: "egg"/"eggs", "yogurt"/"yogourt") and an ordered list of reference IDs across CNF, USDA (SR Legacy preferred) and CoFID. It's plain Swift data, reviewed like code, with a comment per staple saying which form comes first and why.

Starting staples, each checked against the bundled catalogue: milk (fluid 2%, 1%, whole, skim; CoFID semi-skimmed, whole, skimmed), egg (whole raw, hard-boiled), butter (salted/regular, unsalted), rice (white long-grain cooked, raw), oats (dry rolled/regular), cheese (cheddar), chicken (breast meat, raw and roasted), bread (white, whole wheat), yogurt (plain), potato (flesh and skin, raw and baked), apple (raw with skin), banana (raw), coffee (brewed), tea (black, brewed), orange juice (chilled or fresh), sugar (white granulated), flour (white all-purpose).

`ReferenceCatalogue` takes the list as an initialiser parameter that defaults to the shipped list, so unit tests can use their own small list (or none) with fixture catalogues. `search` looks the joined normalised query words up in the list. Listed IDs that matched the query (and weren't excluded) get a tier above quality 0; inside it they sort by source rank, then list position. The tier is never larger than the limit, so the overflow sharing never splits it.

### Processed-qualifier tie-break

**Objective**: Plain forms come before processed ones for every query, not only listed staples.

A fixed set of qualifier words (see Clarifications) lives in the same file. When the catalogue builds each entry, it records the qualifier words in the name. During a search, an entry is flagged when it has a qualifier word that no query word is a prefix of. The flag is a sort key after USDA's dataset order and before the name. The overflow sharing between sources still takes each source's run in sorted order, so when places are short, the plain rows are the ones kept.

### Tests

**Objective**: The ranking is pinned so it can't regress silently.

- `ReferenceCatalogueTests` (fixture catalogues): the curated tier comes first, region's source first, list order kept; a listed ID that doesn't match the query, or is excluded, isn't shown; prefixes and longer queries don't trigger the list; qualifier names sort after plain names of the same quality and source; a qualifier in the query isn't demoted; the existing base-ranking tests run with an empty list and keep their expectations.
- `BundledCatalogueTests` (the real catalogue): every curated ID exists and matches its staple's first query; for each staple, the region's first listed row is the first result in CA, US and GB; the milk pin changes to fluid milk; the existing "first ten start with the food searched for" check stays (adjusted only where curated rows such as CNF's "Grains, rice" legitimately lead).
- `ReferenceCataloguePerformanceTests`' search budget still passes.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **A curated ID disappears or changes meaning when the data is regenerated (plan 68 or a new pin)**: the row would silently drop out.
    - **Mitigation**: `BundledCatalogueTests` fails when a curated ID is missing or no longer matches its staple's query.
- **The qualifier tie-break reorders queries in surprising ways**: for example "dry" also means uncooked for rice and oats.
    - **Mitigation**: it's only a tie-break inside the same match quality and source; rice and oats are on the curated list; the qualifier set leaves out canned and frozen. Before/after top-10 lists for the staples and a few other queries (tuna, beans, corn, peas) go in the PR body.
- **Search speed**: an extra lookup and a flag per match.
    - **Mitigation**: qualifier words are found once per entry when the catalogue loads; the existing performance test keeps its budget.
</details>

<details>
<summary>Implementation Risks</summary>

- **Merge conflicts with plan 68** in `ReferenceCatalogue.swift` or `BundledCatalogueTests.swift`.
    - **Mitigation**: no change to decoding, portions or the generator; the curated data sits in its own file; edits to `ReferenceCatalogue` stay inside `Entry`, its construction and `search`.
- **Recipe import's limit-20 search sees a different top 20.**
    - **Mitigation**: its matcher is order-independent apart from that cut; the HealthCore recipe import tests must still pass.
</details>

## Success Criteria

### Primary Success Criteria

1. Searching "milk" in Canada returns CNF's fluid partly skimmed 2% milk first, and no condensed, dry, powdered or evaporated milk in the first ten; in the US, USDA's 2% milk first; in the UK, CoFID's semi-skimmed milk first.
2. For each curated staple, in CA, US and GB, the region's first listed everyday form is the first reference result.
3. The user's own foods still list above reference foods (no app change), and no generated data file or nutrient value changes.
4. `swift test` in `Packages/HealthCore` passes, including the updated bundled ranking pins and the performance budget.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm every test passes.
2. Print the top 10 reference results for "milk", "egg", "apple", "rice", "yogurt", "coffee", "orange juice" and "sugar" in CA (and "milk" in US and GB) on `origin/main` and on the branch, with a temporary test or script, and paste both into the PR body. Check by eye that plain forms lead and nothing unrelated was injected.
3. Print the top 10 for a few queries outside the list ("tuna", "beans", "corn", "peas", "cranberries") before and after, and check the qualifier tie-break made no everyday form worse.
4. `git diff --stat origin/main` shows no change under `HealthCoreReferenceData/Resources` and nothing outside HealthCore apart from docs and the plan.

## Documentation

- README "Reference foods" > **Search**: say that a plain search for a common staple ("milk", "rice") shows its everyday forms first, and that processed forms (condensed, powdered, dried, …) come after plain ones of the same match.
- CLAUDE.md: one line saying the everyday-form list and the qualifier rule live in HealthCore next to `ReferenceCatalogue`, list reference IDs only (never data edits), and that `BundledCatalogueTests` checks the IDs.
- No UI text changes. No screenshots: the screens are unchanged; only the order of reference results changes, shown as text lists in the PR body.

## Resource Requirements

### Development Skills

Swift (Foundation-only), Swift Testing, familiarity with the CNF, USDA and CoFID naming styles.

### Technical Infrastructure

The Linux VM's Swift toolchain (`swift test` in `Packages/HealthCore`). No Mac VM needed: no app code changes, and CI's Linux job runs the HealthCore tests. No new dependencies.

## Notes

- The curated list is English only, like the bundled data's names.
- Issue #304 tracks the general "Group, food" ranking problem for staples not on the list.

### Change Log

- 2026-12-16: Created (autonomous; user decisions from the coordinator).
- 2026-12-16: Refined: recorded the lead form for cheese, chicken and bread, how the bundled "first ten" check treats curated "Group, food" rows, and deferred own-food ranking (UX finding A21) to issue #305.


### Dependency Diagram

```mermaid
graph TD
    001[Task 001: Everyday forms and qualifier tie-break] --> 002[Task 002: Bundled ranking pins]
    001 --> 003[Task 003: Docs]
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Ranking
**Parallel Tasks:**
- ✔️ Task 001: Curated everyday forms and the qualifier tie-break in ReferenceCatalogue

### ✅ Phase 2: Pins and docs
**Parallel Tasks:**
- ✔️ Task 002: Pin the staples' ranking against the bundled catalogue (depends on: 001)
- ✔️ Task 003: Document the everyday-form ranking (depends on: 001)

### Post-phase Actions

### Execution Summary
- Total Phases: 2
- Total Tasks: 3

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-16

### Results

- `EverydayForms` (HealthCore) lists 17 staples' everyday forms by reference ID across CNF, USDA (SR Legacy) and CoFID, plus the processed-form words. All 74 IDs were checked against the bundled data.
- `ReferenceCatalogue.search` shows a staple's listed forms first when the whole query is that staple, region's source first, and sorts names with processed words after plain names of the same match and source.
- "milk" in Canada now starts with CNF's fluid 2%, 1%, whole and skim milk, then USDA's and CoFID's plain milks; the US and UK start with their own source's 2% and semi-skimmed milk.
- Tests: fixture tests in `ReferenceCatalogueTests`; bundled tests check every listed ID exists, matches every staple query and leads in CA, US and GB. `swift test -Xswiftc -warnings-as-errors` in `Packages/HealthCore`: 448 HealthCoreTests and 34 ReferenceFoodSourcesTests tests pass.
- README and CLAUDE.md updated. No app code, data file or nutrient value changed.

### Noteworthy Events

- Tasks were executed inline by the orchestrator: three small sequential changes to the same few files.
- USDA's chicken form was changed from `fdc:171509` ("with added solution") to `fdc:171077` (plain skinless breast, raw) after seeing the first results.
- Code review gate JSON line, verbatim (first run; the script was run a second time by mistake while looking for its output directory, output not captured, with the same skip):
  `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code paused the shell command and asked for approval before writing the file, and that approval wasn't given. I haven't tried another way, because any other shell command that writes the file would hit the same approval prompt.\n\nThis is the command I ran. It writes the exact content, including the trailing newline:\n\n```bash\nprintf 'strikethroo-readiness:11f40d8a-e3be-4afa-9828-329b3341d496\\n' > strikethroo-readiness.txt\n```\n\nIf you approve the write when prompted, or allow file writes for this workspace, I'll run it again and check the bytes. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. …"}`
- An independent reviewer sub-agent reviewed `git diff origin/main...HEAD`. It found the comparator, overflow sharing, exclusion, normalisation and all 74 IDs correct, and no vacuous assertions.
  - Acted on: plural and spelling aliases ("eggs", "apples", "bananas", "potatoes", "yogourt") didn't match the region's own forms (CNF names "Egg, …"), so "eggs" in Canada led with CoFID's eggs, against the README. Those aliases were removed (only "oat" stays, which matches every listed form), and the bundled tests now run over every listed query.
  - Acted on: `processedWords`' doc now says it matches whole words.
  - Ignored: one-letter query words ("d", "i") exempt processed words that start with them, so the order can shift while typing. That exemption is what makes "egg pow" work, and it only touches the tie-break.

### Necessary follow-ups

- #304: CNF staples named "Group, food" rank below dishes for staples not on the list.
- #305: rank the user's own foods in Add Food search (UX finding A21).
- Plural queries ("eggs", "apples") still miss CNF's singular names. That's how word-prefix search has always worked; not changed here.
