---
id: 1
group: "matching-rules"
dependencies: []
status: "completed"
created: 2026-12-04
skills:
  - swift
  - text-matching
complexity_score: 5
---
# Duplicate matching rules in HealthCore

## Objective
Add a Foundation-only `DuplicateMatcher` to HealthCore that scores how likely an existing Food is the same product as a draft, and returns up to 3 ranked candidates with the reasons they matched. Prove every rule with Linux tests.

## Skills Required
swift, text-matching.

## Acceptance Criteria
- [ ] `FoodMatchDescription` (identifier, name, brand, label basis, serving sizes, nutrients) and `DuplicateMatcher.candidates(for:among:)` exist under `Packages/HealthCore/Sources/HealthCore/Duplicates/`.
- [ ] Names and brands are folded for case, diacritics and punctuation and compared as token sets (word order doesn't matter). A missing brand is neutral; a brand that appears in the other Food's name counts as present.
- [ ] Nutrients are compared per 100 g or per 100 ml (energy, fat, carbohydrate, protein, sugars, sodium) with a relative tolerance and an absolute floor. Incomparable bases give "unknown", not a mismatch.
- [ ] A name-similarity floor gates matches; close nutrients raise the score and clearly different ones lower it. At most 3 results above the threshold, best first, ties broken deterministically. Each result carries its reasons.
- [ ] Tests cover: normalisation (case, accents, punctuation, word order, bilingual names), brand handling, per-serving vs per-100 g vs incomparable bases, the name floor, the threshold, the top-3 limit and ordering, and near-miss non-matches (flavour variants, different brands).
- [ ] `cd Packages/HealthCore && swift test` exits 0 and lists the duplicate-matching tests; `grep -rnE 'import (SwiftUI|SwiftData|UIKit|AppKit)' Packages/HealthCore` finds nothing.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Swift 6, Foundation only (`folding(options:locale:)` is available on Linux). Reuse `LabelBasis`, `ServingSize`, `NutrientValues`.

## Input Dependencies
None.

## Output Artifacts
`DuplicateMatcher`, `FoodMatchDescription`, `DuplicateCandidate` (identifier, score, reasons) for HealthStore (task 2) and the app (task 3).

## Implementation Notes
<details>
Test philosophy, "write a few tests, mostly integration": test custom logic, critical transformations and edge cases; skip trivial getters and framework behaviour; combine related scenarios.

- Make the description generic over its identifier (`FoodMatchDescription<ID: Hashable>`) so HealthStore can use `PersistentIdentifier` and tests can use strings.
- Token folding: lowercase, strip diacritics, replace non-alphanumerics with spaces, drop filler words (and, with, the, de, du, la, le, et, avec…) and percent signs. Compare with a Dice/Jaccard-style token-set similarity.
- Brand inside name: if one side has a brand and the other doesn't, but the other's name contains the brand's tokens, treat the brand as matching and drop those tokens from the name before comparing names.
- Per-serving with a gram weight converts to per 100 g; with a millilitre volume to per 100 ml; otherwise incomparable.
- Use realistic data in tests: Cheerios (General Mills, ⅔ cup 29 g), Honey Nut Cheerios, Greek yogurt variants, Dole juice, bilingual Canadian names ("Yogourt grec nature / Plain Greek Yogurt"), EU per-100 g labels.
</details>
