---
id: 11
summary: "Bundled reference foods for unlabelled items (fruit, vegetables, baking staples) from USDA FoodData Central, the Canadian Nutrient File and UK CoFID, copied into an ordinary Food on first use, with in-app source attribution"
created: 2026-12-03
---

# Plan: Reference Foods

## Original Work Order

> Draft a plan that includes the US, Canadian, and UK foods [in the database we ship], assuming that their licenses allow this. I don't mind attributing the Canadian government. Actually, as a Canadian myself, I would even encourage that.

Context from earlier in the same conversation: the user wants common foods that have no labels (an apple and other fruit and vegetables, baking staples such as sugar and flour) built into the app. The candidate sources were USDA FoodData Central (Foundation Foods and SR Legacy), the Canadian Nutrient File (Health Canada) and UK CoFID (McCance and Widdowson's). Open Food Facts was rejected because it is a barcode database under the ODbL share-alike licence.

## Plan Clarifications

| Question | Answer |
| --- | --- |
| Do the three sources' licences allow shipping their data inside an App Store app? | Research (see Research Findings): yes, all three. USDA is CC0, the Canadian Nutrient File is under the Open Government Licence – Canada 2.0 plus Health Canada's own copyright guidelines, and CoFID is under the UK Open Government Licence v3.0. All allow commercial use, require at most attribution, and have no share-alike, so they don't conflict with GPLv3 or the App Store exception. |
| How do reference foods relate to the user's Foods? | User: a read-only catalogue bundled with the app, outside SwiftData. Using one (logging it, adding it as an ingredient, favouriting it, or Add to My Foods) copies it into an ordinary `Food` tagged with its source ID. Later uses reuse that copy. |
| How much of each dataset ships? | User: a generic subset chosen by committed rules (fruit, vegetables, grains and flours, sugars, dairy, eggs, meat, fish, legumes, nuts, oils, and similar staples). Branded, restaurant, baby-food and mixed-dish rows are left out. |
| The same food often appears in two or three sources. How is it shown? | User: every match is shown, labelled with its source (Canada, USDA or UK), with the user's region ranked first. Values are never merged: Health Canada's terms forbid modifying nutrient values. |
| How is the bundled data produced? | User: a committed generator fetches the pinned source files, checks their SHA-256 hashes, applies the mapping (in HealthCore, tested on Linux), and writes a compact JSON resource that is committed. The app never downloads anything. |
| How visible is the attribution? | User: Health Canada's credit is welcome and should be visible in the app, not just in the README. The app gets a Food Data Sources screen, and each reference food and copied Food names its source. |
| How is UI work shown and judged? | From the Strikethroo hooks and the decision taken across plans 06–10: CI screenshots in light and dark mode, the shared iPad screenshot CI step (added by this plan if no earlier plan has added it), and the Demo Readiness checklist in `POST_EXECUTION.md`. |
| Is backwards compatibility needed? (refinement) | User: no compatibility work beyond the additive field. Existing Foods read `referenceID` as nil ("not from a reference food"), and nothing goes back to link them to the catalogue. |
| How is CoFID's carbohydrate stored, given that it excludes fibre and North American totals include it? (refinement) | User: store it as published under Carbohydrate, the same way the app stores a UK label's "Carbohydrate". CoFID foods show the note "UK figures exclude fibre." |
| What are the Mac menu commands and shortcuts? (refinement) | User: Food > Add to My Foods with ⌥⌘K. Help > Food Data Sources has no shortcut, a recorded exception to CLAUDE.md's shortcut rule, because Help items conventionally have none. ⇧⌘A was considered and rejected: it sits too close to Select All (⌘A), and many apps use it for Deselect All. ⌥⌘K is not used by the app or by plans 03–10. |
| How are USDA's two overlapping datasets shown? (refinement) | User: both ship. Rows and details are tagged "USDA Foundation" or "USDA SR Legacy", so two USDA matches for the same food can be told apart. |
| How many reference results does a search show? (refinement) | Auto-resolved (keeps lists short, like plan 06's limit of 10 recents): up to 50 reference matches per search, after the user's own Foods. |
| What does CoFID's "Tr" (trace) become? (refinement) | Assumption: 0, because a trace amount is below what a label would declare. "N" (present but not measured) becomes unknown. OGL v3 allows adapting CoFID, so this doesn't breach its terms. CNF values are never changed. |

## Research Findings (2026-12-03)

Each source's licence and terms were checked on its official pages, and its files were downloaded and inspected.

### USDA FoodData Central: Foundation Foods and SR Legacy

- **Licence**: the FDC home page says the data "are in the public domain and they are not copyrighted. They are published under CC0 1.0 Universal (CC0 1.0). No permission is needed for their use, but we request that users list FoodData Central as the source of the data, and when possible, notify us of the product that uses the data". Suggested citation: "U.S. Department of Agriculture, Agricultural Research Service, Beltsville Human Nutrition Research Center. FoodData Central. [Internet]. [cited (enter date)]. Available from https://fdc.nal.usda.gov/."
- **Endorsement**: the data terms have no endorsement clause. The app still makes no claim of USDA endorsement and uses no USDA logo.
- **Releases and formats**: Foundation Foods, October 2026 release, JSON or CSV, 424 foods. SR Legacy, April 2018, the final release ("will not be updated"), JSON or CSV, 7,793 foods.
- **Nutrients**: `nutrient.id` (for example 1008 Energy kcal) and the legacy `nutrient_nbr` (208). The `nutrient_nbr` codes match the Canadian Nutrient File's `Nutrient_Code`. Values are per 100 g. Most Foundation Foods have no 1008 Energy value, only "Energy (Atwater Specific Factors)" (2048) or "Energy (Atwater General Factors)" (2047). Of 424 foods, 95 have 1008, 200 have 2048 and 279 have 2047.
- **Portions**: SR Legacy's `food_portion` has household measures with gram weights (an apple with skin: medium 182 g, large 223 g, 1 cup chopped 125 g). 291 of 424 Foundation Foods have portions, often only a reference amount (RACC) or 100-unit measures.
- **Verdict: allowed.** CC0 is GPLv3-compatible and puts no restriction on App Store distribution.

### Canadian Nutrient File (CNF) 2026, Health Canada

- **Licence**: the open.canada.ca record "Canadian Nutrient File, 2026" is published under the **Open Government Licence – Canada 2.0**. OGL–Canada allows copying, modifying, publishing, adapting and distributing "for any lawful purpose", including commercially. It requires the provider's attribution statement (default: "Contains information licensed under the Open Government Licence – Canada.") and a link to the licence where possible. It does not cover "the names, crests, logos, or other official symbols" of the provider, and grants no right to suggest "any official status" or endorsement.
- **Health Canada's copyright guidelines** (CNF 2026 Users' Guide, p. 45): the CNF "may be downloaded and used for both commercial and non-commercial use, without further permission". Health Canada asks that:
  - "You may not modify the nutrient value but you may express it in different serving sizes than the 100g provided in the CNF".
  - "Health Canada be identified as the source (Canadian Nutrient File, Health Canada, 2026)".
  - The CNF is "provided 'as is' without warranty or condition of any kind".
  - "The reproduction is not represented as an official version of the materials reproduced, or as having been made, in affiliation with or with the endorsement of Health Canada".
  - "Users understand that the CNF is intended as a reference tool only and not as medical advice".
- The PDF guides carry a "personal or internal use only" notice. That covers the documents, not the data, and the app doesn't reproduce them.
- **Formats**: relational CSV files (UTF-8 with a byte-order mark) with English and French names: Food Name, Nutrient Amount, Nutrient Name, Measure Name, Measure Weight Conversion, Food Source and CNF Food Group. The dataset has 5,993 foods and 173 nutrients, with values per 100 g edible portion.
- **Nutrients**: `Nutrient_Code` uses the same numbers as USDA's `nutrient_nbr` (208 kcal, 203 protein, 204 fat, 205 carbohydrate, 269 sugars, 291 fibre, 307 sodium, 306 potassium, 301 calcium, 303 iron, 601 cholesterol, 605/606/645/646 trans, saturated, monounsaturated and polyunsaturated fat, 320 vitamin A RAE, 328 vitamin D, 401 vitamin C).
- **Portions**: since 2026, `Measure_Weight_Conversion` is the measure's weight in grams, no longer a factor (apple with skin: 182 g medium, 223 g large, and volume measures such as 125 ml with their gram weight).
- **Overlap**: 4,798 of 5,993 foods carry a USDA code and a Food Source saying they are based on USDA data. Many have Canadian changes, such as fortification or analysed Canadian products. Some rows are branded (Cheerios, Quaker).
- **Verdict: allowed.** The terms are attribution-only with no share-alike, so they don't conflict with GPLv3 or the App Store. Binding constraints for this plan: CNF values ship exactly as published (re-expressing per serving is allowed; rounding or merging is not), the attribution and a no-endorsement statement are shown in the app, and no Government of Canada logos are used.

### UK CoFID 2021 (McCance and Widdowson's), Public Health England

- **Licence**: the GOV.UK publication page says "All content is available under the Open Government Licence v3.0, except where otherwise stated" and "© Crown copyright". Neither the workbook's notes sheet nor the 2021 user guide states anything otherwise, so the open licence covers the whole published dataset. OGL v3 allows copying, publishing, distributing and adapting, and exploiting the information "commercially and non-commercially ... by including it in your own product or application". It requires attribution (default: "Contains public sector information licensed under the Open Government Licence v3.0.") and a link to the licence where possible. It does not allow suggesting "any official status or that the Information Provider and/or Licensor endorse you or your use". It excludes logos and "third party rights the Information Provider is not authorised to license". It is stated to be compatible with CC BY 4.0.
- **Scope**: only the GOV.UK spreadsheet is used. The printed McCance and Widdowson's books (© Royal Society of Chemistry) and the Quadram Institute's CoFID API (CC BY-NC-SA 4.0) are not used.
- **Format**: one `.xlsx` workbook (2,887 foods across Proximates, Inorganics, Vitamins and fatty-acid sheets), with values per 100 g (alcoholic drinks per 100 ml). "Tr" means trace and "N" means present but not reliably measured.
- **Nutrients**: CoFID's own codes (KCALS, PROT, FAT, CHO, TOTSUG, AOACFIB, SATFOD, MONOFOD, POLYFOD, FODTRANS, CHOL, NA, K, CA, FE, VITD …). CHO is *available* carbohydrate, which excludes fibre. The app's `totalCarbohydrate` follows North American labels, which include fibre. Vitamin A is given as retinol equivalents, not RAE.
- **Portions**: none. Some rows are "weighed with skin" or "as purchased", which are per 100 g including inedible parts.
- **Verdict: allowed**, with low residual risk from the third-party-rights exclusion, which the provider states nothing about.

### Licence conclusion for the project rule

The bundled data is CC0, OGL–Canada 2.0 and OGL-UK v3.0. All three allow commercial use, require at most attribution, and have no share-alike or other terms that conflict with GPLv3 or with the App Store additional permission. The data stays under its own licences and is listed separately from the code. No code dependency is added.

Sources: [FoodData Central (licensing)](https://fdc.nal.usda.gov/), [FDC downloads](https://fdc.nal.usda.gov/download-datasets/), [Canadian Nutrient File, 2026 on open.canada.ca](https://open.canada.ca/data/en/dataset/1b6139bd-ed7e-4043-bc28-ff00e10f3109) (including the CNF 2026 Users' Guide PDF), [Open Government Licence – Canada 2.0](https://open.canada.ca/en/open-government-licence-canada), [Archived 2015 CNF copyright guidelines](https://www.canada.ca/en/health-canada/services/food-nutrition/healthy-eating/nutrient-data/copyright-guidelines-canadian-nutrient-file.html), [CoFID on GOV.UK](https://www.gov.uk/government/publications/composition-of-foods-integrated-dataset-cofid), [Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/).

## Executive Summary

Today every Food is typed or scanned from a label, which leaves out the foods with no label at all: an apple, a carrot, a cup of flour or a spoonful of sugar. This plan ships a read-only catalogue of a few thousand generic foods with the app, drawn from the three national food composition databases the user cares about: USDA FoodData Central, Health Canada's Canadian Nutrient File and the UK's CoFID. Searching Foods, or searching while adding a food to a meal, now also shows matching reference foods, each labelled with its source and with the user's own region listed first. Choosing one logs it like any other food, with its household portions ("1 medium (182 g)") ready to pick.

Reference foods stay outside the synced database. The first time one is used, it is copied into an ordinary `Food` that remembers its source ID, and later uses reuse that copy. Everything else then works without change: snapshots and history, favourites and recents (plan 06), backup (plan 07), duplicate detection (plan 08) and recipes (plan 10). Thousands of catalogue rows never touch iCloud.

The data is produced by a committed generator that downloads pinned source files, checks their hashes, applies a mapping tested on Linux, and writes a committed JSON resource, so builds stay offline and reproducible. Values are kept exactly as published, as Health Canada's terms require. A Food Data Sources screen, reachable from Settings and the Mac's Help menu, credits Health Canada, USDA and Public Health England with their licences and no-endorsement statements, and every reference food names its source.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Foods exist only if the user types or scans a label | A bundled catalogue of generic reference foods from USDA, CNF and CoFID is searchable from Foods and the Add Food picker | Unlabelled foods (fruit, vegetables, baking staples) are the hardest to enter |
| Foods search covers only the user's Foods | Search shows the user's Foods, then Reference Foods, labelled by source, user's region first | Find "apple" without creating it first |
| No notion of where a Food's values came from | A copied Food records its reference source ID (one optional field in the next schema version) and shows its source | Reuse the same copy; keep attribution with the data |
| No credits for third-party data | A Food Data Sources screen (Settings on iOS, Settings and Help menu on the Mac) with each source's citation, licence and no-endorsement statement | Licence terms, and the user wants Health Canada credited visibly |
| No food composition data in the repo | A committed generator plus a committed JSON resource in HealthCore, with Linux tests | Offline, reproducible builds; the mapping is tested |

### Background

- Builds on plan 03 (archived): `Food` has a name, optional brand and notes, a `LabelBasis` (`.per100Grams` suits every reference food), `ServingSize` entries with gram weights, and `NutrientValues` keyed by `Nutrient` raw values (missing means unknown). `FoodEntry` snapshots the Food at log time.
- Plans 04–10 come first and add their own schema versions. This plan adds **the next schema version** after whichever is current when it runs, with a lightweight migration stage. It does not hard-code a version number.
- CloudKit modelling rules apply (CLAUDE.md): no unique attributes, every stored property optional or defaulted, optional relationships, no `.deny`, additive changes only.
- HealthCore is Foundation-only and must build and test on Linux. SwiftPM resources (`Bundle.module`) work there, so the catalogue and its loader can live in HealthCore.
- Code identifiers use US spelling. UI text uses Canadian spelling, as elsewhere in the app.
- Constraints: no SaaS, servers or runtime downloads; no paid Apple Developer account; no new code dependencies.

## Architectural Approach

```mermaid
graph LR
  subgraph Sources["Pinned source files (fetched by the generator only)"]
    FDC[USDA Foundation + SR Legacy]
    CNF[CNF 2026 CSV]
    CoFID[CoFID 2021 xlsx]
  end
  subgraph HealthCore["HealthCore (Foundation, Linux-tested)"]
    Gen[ReferenceFoodsGenerator executable]
    Map[Source mappers + subset rules]
    JSON[(ReferenceFoods.json resource)]
    Cat[ReferenceCatalogue: load + search + region ranking]
  end
  subgraph HealthStore["HealthStore (SwiftData)"]
    Field["Food.referenceID (next schema version)"]
    Copy[ReferenceFoodStore.food for reference]
  end
  subgraph App["HealthTracker (SwiftUI)"]
    Search[Foods + Add Food search sections]
    Detail[Reference food detail]
    Credits[Food Data Sources screen]
    Cmds[Mac commands]
  end
  FDC & CNF & CoFID --> Gen --> Map --> JSON --> Cat
  Search --> Cat
  Detail --> Copy --> Field
  Cmds --> Copy
  Credits --> Cat
```

### Source Mapping and Subset Rules in HealthCore

**Objective**: Turn each source's rows into one common reference-food shape, deterministically and with tests.

- **Reference food value type**: a stable ID (`cnf:1696`, `fdc:171688`, `cofid:14-319`), the source (USDA, CNF, CoFID), the dataset name (for USDA: Foundation Foods or SR Legacy), the English name as published, a food group, nutrients per 100 g as `NutrientValues`, and portions as `ServingSize` entries with gram weights. The basis is always per 100 g.
- **Nutrient mapping**: one table from USDA `nutrient_nbr` / CNF `Nutrient_Code` to `Nutrient` (the codes are shared), and one from CoFID codes to `Nutrient`. Every unit is converted to the catalogue's canonical unit (g, mg, µg, kcal) without rounding. A nutrient a source doesn't report stays unknown, never zero.
- **Energy**: kcal as published (USDA 1008, CNF 208, CoFID KCALS). For Foundation Foods without 1008, use 2048 (Atwater specific) and then 2047 (Atwater general). These are published values, not calculations.
- **CoFID special values**: "Tr" (trace) becomes 0 and "N" becomes unknown (Plan Clarifications). Retinol equivalents are not mapped to `vitaminA`, which is RAE, so CoFID vitamin A stays unknown.
- **CoFID carbohydrate**: CHO (available carbohydrate, excluding fibre) is stored as published under `totalCarbohydrate`, as a UK label's "Carbohydrate" already is. The reference food records its source, so the UI can show the note "UK figures exclude fibre." on CoFID foods (Plan Clarifications).
- **Portions**: SR Legacy and Foundation `food_portion` rows (amount, unit or description, modifier and gram weight) and CNF measure weights become named `ServingSize` entries, such as "1 medium (3" dia)" with 182 g or "125 ml" with 132.1 g. Reference-amount (RACC) and "100 g" rows are dropped because grams can always be entered. CoFID foods have no portions, and grams are always available.
- **Subset rules** (committed with the generator and listed in its output):
  - Include the food groups for fruit and juices, vegetables, cereal grains, flours and pasta, dairy and eggs, fats and oils, nuts and seeds, legumes, beef, pork, poultry, lamb, veal and game, fish and shellfish, spices and herbs, sweets (for sugars, honey and syrups) and non-alcoholic beverages. CoFID's group codes are mapped to the same set.
  - Exclude baby foods, fast foods, restaurant foods, mixed dishes and meals, snacks, breakfast cereals, baked products, soups and sauces, sausages and luncheon meats, alcoholic drinks and quality-control materials.
  - Exclude branded rows: USDA descriptions with an all-capitals brand name; CNF rows whose values were supplied by manufacturers (Food Source 6 and 26); and a short, committed deny-list for the brand names that remain.
  - Exclude CoFID rows "weighed with" skin, bones or other inedible parts, which aren't per 100 g edible.
  - Every rule is a pure function with tests. The generator prints a per-source, per-group count so a reviewer can sanity-check the subset.
- **Search and ranking** (`ReferenceCatalogue`): loads the JSON lazily once and searches names case-, accent- and word-order-insensitively (so "apple raw" matches "Apples, raw, with skin"). Results are ordered by match quality, then by the user's region source (CA → CNF, US → USDA, GB and other UK regions → CoFID, anywhere else → USDA, CNF, CoFID), then by name. Up to 50 reference matches are returned (Plan Clarifications). The region is passed in as a value, so HealthCore stays free of UI and is testable.

### Generator and Bundled Resource

**Objective**: Produce the catalogue reproducibly, with no network access at build or run time.

- A `ReferenceFoodsGenerator` executable target in the HealthCore package (Foundation only, plus `FoundationNetworking` and `FoundationXML` on Linux). It downloads each source from a pinned URL, checks it against a committed SHA-256, extracts it (the system `unzip` tool for the ZIP and `.xlsx` files), parses it (CSV, JSON and the workbook's sheet XML) and runs the mappers and subset rules.
- Output: `ReferenceFoods.json` in HealthCore's resources. It holds a header (each source's name, version, download URL, hash, citation and licence) and a compact array of foods (short keys, nutrients keyed by `Nutrient` raw value, numbers exactly as published). The aim is to stay under 5 MB. If the result is larger, the plan records the actual size and how it was handled.
- The generator is run by hand when a source updates. It is not part of the app build or CI, so CI needs no network for it. The source files themselves are never committed.
- A HealthCore test decodes the committed resource and checks: every source's header is present; IDs are unique; every food has a name, a positive energy value and only known nutrient keys; there are no excluded groups or deny-listed brands; and spot values for "Apples, raw, with skin" (USDA and CNF), "Sugars, granulated", white all-purpose flour, and a CoFID apple match their source rows. The spot values are taken from the source files at execution time.
- Mapper tests use small committed fixture excerpts (a few rows of each source format), not the full files.

### Copying a Reference Food into the User's Foods

**Objective**: Make a reference food a normal `Food` the moment it's used, exactly once per device library.

- **Schema**: the next schema version adds `referenceID: String?` to `Food`, with a lightweight migration stage. Nothing else changes.
- **`ReferenceFoodStore.food(for:in:)`** in HealthStore returns the existing copy (a `Food` whose `referenceID` matches) or creates one. If sync has produced several copies, it picks the oldest by `createdAt`, like the other per-record helpers. The created Food has the published name, no brand, `.per100Grams`, the portions as serving sizes and the nutrients. Notes stay empty because they belong to the user. This is the only way reference copies are written (documented in CLAUDE.md, like `DailyActivityStore.upsert`).
- The copy is an ordinary Food: the user can rename or edit it, and it then no longer matches the source. That's their data. Deleting it leaves logged entries intact (plan 03's nullify rule), and the next use creates a fresh copy.
- Callers wrap the copy and what follows it (logging an entry, adding an ingredient, favouriting) in one `modelContext.edit(undoManager:)`, so one Undo removes both.

### Reference Foods in the UI

**Objective**: Find and log unlabelled foods in the flows that already exist, with the sources visibly credited.

- **Foods**: while the search field has text, the list shows the user's matching Foods, then a **Reference Foods** section. Each reference row shows the name, a source tag ("Canada", "USDA Foundation", "USDA SR Legacy" or "UK", with a VoiceOver label such as "Source: Canadian Nutrient File, Health Canada") and energy per 100 g in the user's energy unit. A reference food that already has a copy is shown once, as the user's Food. With an empty search the Foods list is unchanged. Its empty state ("No Foods") gains a line saying that searching also finds common foods such as apples or flour.
- **Reference food detail** (read-only, opened from a reference row): name, source and dataset, nutrients per 100 g in label order (unknown ones left out, and "UK figures exclude fibre." under Carbohydrate for CoFID foods), the portions with their weights, the source's citation with a "Not endorsed by …" line, and an **Add to My Foods** button that copies it and opens the new Food.
- **Add Food picker** (`EntryForm`): the same Reference Foods section appears when searching. Choosing a reference food opens the existing amount screen with its portions and grams. Saving copies it and logs the entry in one undoable step. Plan 10's ingredient picker reuses the same search component (see Integration Strategy).
- **Copied Food**: the Food form shows a read-only **Source** row (for example "Canadian Nutrient File, Health Canada, 2026 · food code 1696") when `referenceID` is set. For a CoFID copy it also shows "UK figures exclude fibre."
- **Food Data Sources screen**: lists the Canadian Nutrient File first, then USDA FoodData Central, then CoFID. Each entry gives the publisher, version, citation, licence name with a link, attribution statement and no-endorsement statement, followed by a short "reference only, not medical advice" note. It is read from the JSON header, so it always matches the shipped data. On iOS it is in Settings under an About section. On the Mac it is in Settings and in **Help > Food Data Sources** (no shortcut, a recorded exception), and the standard About panel's credits name the three sources.
- **Mac commands**: **Food > Add to My Foods (⌥⌘K)** acts on the selected reference row in the focused window's Foods list, is disabled otherwise, and can be undone ("Undo Add to My Foods"). If plan 06 hasn't added the Food menu yet, this plan adds it. **Help > Food Data Sources** opens the sources screen, with no shortcut by decision (Plan Clarifications). Two windows search independently, through the existing focused-value plumbing.
- **Demo ready**: real states throughout, including no matches in either section, a reference food with no portions (grams only), and long names that wrap rather than truncate. Units follow the user's settings, VoiceOver labels are on source tags and buttons, and Dynamic Type works.

### UI Tests and Evidence

**Objective**: Prove the flows on iOS and macOS with demo-ready evidence.

A `ReferenceFoodsTests` UI test uses the real bundled catalogue and the in-memory store, seeded with a few realistic user Foods ("Greek yogurt, plain 2%", "Whole wheat bread"). It:

1. Searches Foods for "apple" and screenshots the Reference Foods section with source tags, including both USDA datasets and a CoFID apple with its fibre note (locale set to en_CA so CNF ranks first).
2. Opens a reference apple's detail and screenshots it, then taps Add to My Foods and confirms the Food appears with its Source row.
3. In a new meal, searches "flour" in Add Food, picks a reference flour, chooses "1 cup" and saves. It confirms the entry's energy on Today, then undoes and confirms both the entry and the copy are gone.
4. Opens Food Data Sources and screenshots it.
5. On macOS, does steps 1–2 through Food > Add to My Foods and ⌥⌘K, and opens Help > Food Data Sources.

Screenshots are taken on the iOS Simulator (iPhone and iPad) and macOS, in light and dark mode. For iPad, add the shared iPad screenshot CI step if no earlier plan has added it yet: it runs the screenshot UI tests on an iPad simulator, only when app code changes, and is linted with `actionlint`. A video records the search, pick and log flow on iOS.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Definitions differ between sources**: CoFID's carbohydrate excludes fibre; vitamin A units differ; Foundation Foods often lack the standard energy value.
    - **Mitigation**: Explicit mapping rules with tests, unknown rather than guessed values, and the CoFID carbohydrate rule decided in refinement and documented.
- **Modifying CNF values by accident**: rounding, unit conversion or merging could breach Health Canada's "may not modify the nutrient value" condition.
    - **Mitigation**: Numbers are written as published, conversions are exact unit scaling only (for example mg to g by a power of ten), and the CNF spot-value tests compare against the source rows.
- **Bundle size and memory**: a few thousand foods as JSON could slow launch if loaded eagerly.
    - **Mitigation**: Load lazily on first search, keep keys short, aim for under 5 MB, and record the measured size.
- **Sync duplicates of a copy**: two devices could each copy the same reference food before syncing.
    - **Mitigation**: `ReferenceFoodStore` picks the oldest copy deterministically. Plan 08's Merge Foods can combine leftovers. This is noted in the two-device checklist.
- **Source files change or move**: SR Legacy is frozen, but Foundation Foods and CNF update.
    - **Mitigation**: Pinned URLs and hashes make a regeneration fail loudly. Updating is a deliberate, reviewed change to the resource.
</details>

<details>
<summary>Implementation Risks</summary>

- **Scope creep**: barcodes, French names, browse-by-category, editing reference values, or online updates are tempting.
    - **Mitigation**: Out of scope (see Notes).
- **The subset rules miss staples or let junk through**: rules over three different group systems are imperfect.
    - **Mitigation**: The generator's count report and a spot list of expected staples (apple, banana, carrot, potato, white and whole-wheat flour, granulated and brown sugar, butter, egg, milk, rice, oats, chicken breast) are checked by a test.
- **Apple code unverifiable on Linux**: HealthStore and app code compile only on CI or a Mac.
    - **Mitigation**: Keep mapping, rules and search in HealthCore. Push in small steps and use CI as the compiler.
</details>

<details>
<summary>Licensing Risks</summary>

- **Attribution or endorsement wording drifts from the licences**: the in-app credits must match each source's terms.
    - **Mitigation**: The wording lives in the generator's committed source metadata (quoted from the Research Findings) and is rendered from the JSON header. A test checks that each header has a citation, licence URL and no-endorsement text.
- **CoFID third-party rights**: OGL excludes rights the provider can't license, and CoFID doesn't list any.
    - **Mitigation**: Use only the GOV.UK spreadsheet (never the RSC books or the Quadram API). Recorded as a known, low risk.
</details>

## Success Criteria

### Primary Success Criteria

1. `swift test` in `Packages/HealthCore` passes on Linux, with tests for each source mapper (nutrient codes, units, energy fallback, "Tr"/"N", portions), the subset rules, search normalisation and region ranking, and the committed resource's integrity and spot values.
2. `ReferenceFoods.json` is committed, generated by the committed `ReferenceFoodsGenerator` from pinned, hash-checked sources, and contains only the generic subset. The app makes no network request for it.
3. The next schema version adds only `Food.referenceID` (optional), is listed in `HealthStoreMigrationPlan` with a migration stage, and keeps every earlier version. The CloudKit rules still hold.
4. HealthStore tests pass on macOS CI for `ReferenceFoodStore`: create, reuse, oldest-wins with duplicates, and one-step undo of a copy together with an entry.
5. Searching Foods or Add Food for "apple" shows Reference Foods labelled by source, with the locale's region first. Logging a reference food by portion or grams creates one Food copy and one entry, and later uses reuse the copy.
6. The Food Data Sources screen shows the Canadian Nutrient File citation "(Canadian Nutrient File, Health Canada, 2026)", the USDA and CoFID citations, each licence with a link, and the no-endorsement statements. It is reachable from Settings on iOS, and from Settings and Help > Food Data Sources on the Mac.
7. On macOS, Food > Add to My Foods (⌥⌘K) works on the focused window's selection, is disabled when nothing applicable is selected, and can be undone. Help > Food Data Sources opens the sources screen and has no shortcut.
8. **Demo ready**: the Foods and Add Food search sections, the reference detail, the Source row and the Food Data Sources screen meet the Demo Readiness checklist on iPhone, iPad and Mac in light and dark mode, with realistic data. Anything CI can't check is listed as unverified in the PR.
9. `ReferenceFoodsTests` passes on the iOS Simulator and macOS, and its screenshots and video are embedded in the plan's PR.
10. No new third-party code dependency. The data licences are listed in the README.

## Self Validation

1. On Linux, run `swift test` in `Packages/HealthCore` and confirm exit code 0, with test names covering each area in Success Criterion 1.
2. Run `grep -rnE 'import (SwiftUI|UIKit|AppKit|HealthKit|SwiftData)' Packages/HealthCore` and confirm there are no matches.
3. Run the generator on Linux and confirm it reproduces the committed `ReferenceFoods.json` byte for byte (`git diff --exit-code`). Record its per-source, per-group counts and the file size in the PR.
4. Pick five foods (an apple and granulated sugar from CNF, white flour from USDA, an apple from CoFID, one Foundation Food that only has Atwater energy). Compare each one's energy, protein, fat, carbohydrate and sodium in the JSON with the downloaded source rows, and confirm they are identical.
5. Run `grep -rnE '@Attribute\(\.unique|deleteRule: \.deny' Packages/HealthStore` and confirm there are no matches. Read the migration plan and confirm the new version follows the previous one with a stage and that no earlier version was removed.
6. If a workflow changed, run `actionlint` and confirm there are no findings. If `project.yml` changed, parse it as YAML.
7. Push the branch, then use `gh run watch` and `gh run view --log-failed` until every CI job passes. Download `ui-media` and check each `ReferenceFoodsTests` screenshot (iPhone, iPad, macOS, light and dark) against the Demo Readiness checklist: source tags readable, energy in the chosen unit, attribution text complete, no truncation, no placeholder text.
8. Upload the screenshots and video to the PR with `gh pr edit --attach`, per the POST_EXECUTION hook, and verify the attachments. List any real-Mac checks (shortcuts, two windows on hardware) as unverified.

## Documentation

Yes:

- **README.md**: a "Reference foods" paragraph (what ships, the subset rules, copy on first use), a "Data sources and licences" section with each source's citation, licence and link, kept separate from the code licence, how to regenerate the catalogue, and "copy a reference food on one device and see the same Food on the other" added to the two-device sync checklist.
- **CLAUDE.md**: reference copies are written only through `ReferenceFoodStore`; Help > Food Data Sources is a recorded exception to the shortcut rule; `ReferenceFoods.json` is generated and is never edited by hand; CNF values must not be modified (only re-expressed per serving); and any new data source needs a licence check under the dependency rule.

## Resource Requirements

### Development Skills

Food composition data (nutrient definitions, Atwater factors, portion weights); Swift value types, parsing (CSV, JSON, spreadsheet XML) and Swift Testing; SwiftData versioned schemas under CloudKit rules; SwiftUI search, lists and commands; XCUITest screenshots.

### Technical Infrastructure

Foundation only (plus `FoundationNetworking` and `FoundationXML` in the generator), the system `unzip` tool for the generator, and existing CI. No new third-party dependencies. Network access is needed only when someone runs the generator.

### Data

USDA FoodData Central Foundation Foods (October 2026) and SR Legacy (April 2018), Canadian Nutrient File 2026, and CoFID 2021, under the licences in Research Findings.

## Integration Strategy

- **Plan 06 (quick logging)**: favouriting or logging a reference food goes through the copy, so `Food.isFavorite` and recents apply to the copy. Starring a reference row copies it and favourites it in one undo step.
- **Plan 07 (export and backup)**: `Food.referenceID` must be added to the backup format and CSV, which plan 07's completeness test enforces.
- **Plan 08 (duplicate detection)**: copies are ordinary Foods, so they can be matched and merged. A merge keeps the kept Food's `referenceID`. If the kept Food has none, it takes the first merged Food's, so later uses keep reusing it.
- **Plan 10 (recipes)**: the ingredient picker gets the same Reference Foods search section. Choosing one copies it with `ReferenceFoodStore` inside the recipe edit's undo group, then adds it as an ingredient.
- Whichever of these plans lands later adapts to the other. This plan rebases onto the current schema and pickers when it runs.

## Notes

- Out of scope: barcodes and Open Food Facts; branded foods; French or other localized names (CNF's French names are not shipped); browsing by category without searching; editing reference values in place; updating the catalogue at run time; nutrients outside the current `Nutrient` catalogue; logging a reference food without creating a Food.
- USDA asks to be told about products that use FDC data. That is optional and is left to the user.

### Decision Log

- **Rejected shortcut ⇧⌘A for Add to My Foods**: it sits too close to Select All (⌘A), and many apps use it for Deselect All. ⌥⌘K was chosen instead.
- **No merging across sources**: Health Canada's terms forbid modifying CNF values, and the sources define nutrients differently (for example carbohydrate), so every match is shown separately.

### Change Log

- 2026-12-03: Refined. User decisions: no backwards compatibility work beyond the additive `Food.referenceID`; CoFID carbohydrate stored as published with the note "UK figures exclude fibre."; Food > Add to My Foods uses ⌥⌘K (⇧⌘A rejected) and Help > Food Data Sources has no shortcut, as a recorded exception; both USDA datasets ship, tagged "USDA Foundation" and "USDA SR Legacy". Also recorded: up to 50 reference results per search (auto-resolved), and "Tr" becomes 0 (assumption).

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    01[Task 01: Reference catalogue core] --> 02[Task 02: Source mappers and generator]
    01 --> 03[Task 03: SchemaV7 and ReferenceFoodStore]
    01 --> 04[Task 04: Reference foods UI]
    03 --> 04
    04 --> 05[Task 05: UI tests and iPad screenshots]
    02 --> 06[Task 06: Documentation]
    03 --> 06
```

### ✅ Phase 1: Catalogue core
**Parallel Tasks:**
- ✔️ Task 01: Reference food model, catalogue loading, search and region ranking

### ✅ Phase 2: Data and store
**Parallel Tasks:**
- ✔️ Task 02: Source mappers, subset rules, generator and the committed catalogue (depends on: 01)
- ✔️ Task 03: SchemaV7 with Food.referenceID, ReferenceFoodStore, undo, backup and recipes (depends on: 01)

### ✅ Phase 3: UI and documentation
**Parallel Tasks:**
- ✔️ Task 04: Reference foods UI (depends on: 01, 03)
- ✔️ Task 06: Document reference foods, data licences and the rules (depends on: 02, 03)

### ✅ Phase 4: UI tests
**Parallel Tasks:**
- ✔️ Task 05: ReferenceFoodsTests UI tests and iPad screenshots (depends on: 04)

### Post-phase Actions

### Execution Summary
- Total Phases: 4
- Total Tasks: 6


## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-04

### Results
HealthCore ships a read-only catalogue of 10,530 generic foods as the generated `ReferenceFoods.json` (about 4.8 MB). The foods come from the Canadian Nutrient File 2026, USDA FoodData Central (Foundation and SR Legacy) and CoFID 2021. The app makes no network request for them.

`ReferenceFoodsGenerator` runs outside the app build and CI. It downloads pinned, checksummed files, applies `SubsetRules` and maps nutrients per source. Regenerating reproduces the committed file. `ReferenceCatalogue` searches by word prefix and ranks results by how well they match the first segment of the name, then by region. When a match tier overflows the 50 places, the places are shared between the sources.

`SchemaV7` adds optional `Food.referenceID`, with a lightweight V6→V7 stage. `ReferenceFoodStore.food(for:in:)` copies a reference food once and then reuses the copy (the oldest, if sync made several). `referenceID` is covered by undo (`UndoableModels.swift`), backup export and restore, `docs/backup-format.md` and the tests.

Recipes copy a reference ingredient in the same edit and recompute their totals from the saved copies. Merge Foods keeps the kept food's own `referenceID`; this is documented and tested.

Foods, Add Food and Add Ingredient show Reference Foods sections. A reference food has a detail view, Add to My Foods and a favourite star, and a copy shows a Source row. Food > Add to My Foods (⌥⌘K) works on the Mac and is undoable. Help > Food Data Sources opens a window and has no shortcut, which is a recorded exception. The credits also appear in Settings and the About panel.

`ReferenceFoodsTests` covers macOS, iPhone and iPad, with light and dark screenshots. On Linux, HealthCore passes 137 tests plus 12 tests against the bundled catalogue.

### Noteworthy Events
- Review gate JSON line, verbatim. Code Review: Failed, no certified review:

  ```json
  {"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM stdout: I didn't create `strikethroo-readiness.txt`. The shell command was stopped before it ran: Claude Code asks for approval before a shell command writes files in this workspace, and that approval wasn't given.\n\nThis is the command I tried:\n\n```bash\nprintf 'strikethroo-readiness:5250761e-895c-4ef9-b965-e7fc03fa9874\\n' > strikethroo-readiness.txt\n```\n\nTo go ahead, approve the write when prompted, or add a permission rule that allows it, and I'll run it again and check the file's bytes. You can also run that command yourself. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM stdout: I didn't create `strikethroo-readiness.txt`. The shell command was stopped before it ran: Claude Code asks for approval before a shell command writes files in this workspace, and that approval wasn't given. This is the command I tried: ```bash printf 'strikethroo-readiness:5250761e-895c-4ef9-b965-e7fc03fa9874\\n' > strikethroo-readiness.txt ``` To go ahead, approve the write when prompted, or add a permission rule that allows it, and I'll run it again and check the file's bytes. You can also run that command yourself. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}
  ```

  The gate produced no findings, so nothing was acted on. The review is uncertified, not clean.
- A separate independent review, by a fresh subagent given the diff, found three issues. All three were fixed with tests, and none were ignored:
  - Copies dropped out of searches that matched their reference food. `Food.matches` now accepts word-prefix matches.
  - A recipe's totals used the reference values instead of an existing copy the user had edited. Totals are now recomputed after the copies resolve.
  - CoFID phonetic runs leaked into food names. The XLSX shared-strings parser now skips `rPh`.
- Search was retuned twice so each source's closest match shows: segment-quality tiers, then per-source sharing. Before that, the CNF flour and the CoFID apple fell outside the top 50.
- UI test problems on CI or the Mac VM, each root-caused:
  - On macOS, the Add Food sheet's own undo manager isn't the window's, so `EntryForm` now takes the presenter's.
  - The Mac search field keeps first responder, so ⌘Z there means Undo Typing. The test tabs to the list first.
  - XCTest reads the Edit menu item's title as "Undo", so the test checks the undo's result instead.
  - On iPad the search field sits behind a toolbar Search button, Clear collapses the search, and the detail sheet's form loads rows lazily (the test scrolls to the fibre note).
  - On iPhone, searching hides the tab bar.
- Plan 10 (#53) was squash-merged while this branch was stacked on it. GitHub closed the stacked PR #66 when its base branch was deleted. main was merged in with #53's head (b34a451) as the merge base, so plan 10's files took main's versions without hand resolution, and a new PR replaced #66.

### Necessary follow-ups
- Unverified: iCloud sync of copies between devices (README sync check 11) and CloudKit schema deployment of `referenceID`.
- Unverified: undo of Add to My Foods and of logging a reference food on iOS (tested on the Mac only), two Mac windows at once, VoiceOver, large Dynamic Type, real devices, and search speed on older devices.
- Recheck the data licences when the pinned sources are updated. CNF and CoFID publish new editions under their own terms.
