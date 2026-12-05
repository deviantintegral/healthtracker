---
id: 1
group: "healthcore-rules"
dependencies: []
status: "completed"
created: 2026-12-04
skills:
  - swift
  - unit-testing
complexity_score: 6
complexity_notes: "Amount parsing and food ranking share the normalisation rules and the 'confirm when unsure' contract, so they stay in one task."
---
# SpokenFoodMatcher in HealthCore

## Objective
Add the Foundation-only rule that matches a spoken food phrase (and optional amount phrase) against the user's Foods and their servings, returning one match, a food that needs an amount, several candidates, or none, with Linux tests.

## Skills Required
Swift value types and string handling; Swift Testing.

## Acceptance Criteria
- [x] `SpokenFoodMatcher.match(food:amount:candidates:)` returns `.single(id, EntryAmount)`, `.needsAmount(id, [ServingSize])`, `.several([id])` (best first, at most five) or `.none`.
- [x] Normalisation ignores case, diacritics, punctuation, plurals and leading articles. Exact name (or name plus brand, either order) beats a prefix match, which beats a word match. Only an exact match with exactly one winner can be `.single` or `.needsAmount`; every other match is `.several`, even with one candidate.
- [x] Favourites, then recency, only order ties and never promote a weak match.
- [x] Amounts: a named serving ("a medium" → "1 medium (118 g)"), a count of a serving with its quantity taken into account ("a cup" against "½ cup (40 g)" → 2 servings), grams and millilitres when `ServingScaler.canScale` allows, number words, "half a", digits. With no amount the default is `AmountPrefill.initialAmount` (last amount), then one of the label's own serving; with neither, `.needsAmount`. An amount that fits no serving or basis is `.needsAmount`, never a guess.
- [x] A phrase like "a medium apple" or "two slices of toast" with no separate amount is split into amount and food when a food's name ends the phrase.
- [x] `cd Packages/HealthCore && swift test` exits 0 with tests for exact/prefix/word tiers, ties, plurals, brand, an unknown serving, a basis that can't take grams, the default amount, and the phrase split.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation only (CLAUDE.md). All public types `Sendable` and `Hashable`. Reuse `ServingScaler`, `AmountPrefill`, `EntryAmount`, `LabelBasis`, `ServingSize`.

## Input Dependencies
None.

## Output Artifacts
`Packages/HealthCore/Sources/HealthCore/Siri/SpokenFoodMatcher.swift` and its tests, used by HealthIntents' `LogFoodIntent` and `FoodEntity`'s string query.

## Implementation Notes
<details>

Public API (keep these names; later tasks call them):

```swift
public struct SpokenFoodCandidate<ID: Hashable & Sendable>: Hashable, Sendable {
    public var id: ID
    public var name: String
    public var brand: String?
    public var basis: LabelBasis
    public var servingSizes: [ServingSize]
    public var isFavorite: Bool
    public var lastLoggedAt: Date?
    public var lastAmount: EntryAmount?
    public init(id:name:brand:basis:servingSizes:isFavorite:lastLoggedAt:lastAmount:)
}

public enum SpokenFoodMatch<ID: Hashable & Sendable>: Hashable, Sendable {
    case single(ID, EntryAmount)
    case needsAmount(ID, [ServingSize])   // ServingScaler.allServings for the food
    case several([ID])                    // best first, at most `maxCandidates`
    case none
}

public enum SpokenFoodMatcher {
    public static let maxCandidates = 5
    public static func match<ID>(food: String, amount: String?, candidates: [SpokenFoodCandidate<ID>]) -> SpokenFoodMatch<ID>
    /// Candidates ranked for a free-text search (entity string query): every tier, best first, ties by favourite then recency then name.
    public static func ranked<ID>(_ phrase: String, candidates: [SpokenFoodCandidate<ID>]) -> [SpokenFoodCandidate<ID>]
    /// Resolves a spoken amount for one food; nil when it fits nothing (or nothing was said and there is no default).
    public static func amount(_ spoken: String?, basis: LabelBasis, servingSizes: [ServingSize], lastAmount: EntryAmount?) -> EntryAmount?
}
```

Rules:
- Normalise: lowercase, fold diacritics (`folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)`), replace punctuation with spaces, collapse whitespace, drop leading articles ("a", "an", "the", "some", "my"), singularise each word ("ies"→"y", "ches"/"shes"/"xes"/"sses"→drop "es", trailing "s" not after "s"→drop). Apply identically to food names, brands and the spoken phrase.
- Tiers: 3 exact (phrase == name, or == "name brand" / "brand name"); 2 prefix (name starts with phrase on a word boundary); 1 word (every phrase word appears among name+brand words); 0 none. Use the highest non-empty tier.
- Tier 3 with one candidate: resolve its amount with `amount(...)`; `.single` if resolved, else `.needsAmount(id, ServingScaler.allServings(basis:servings:))`. Tier 3 with several, or tiers 1–2: `.several` (top five). No tier: try the phrase split (below), else `.none`.
- Phrase split (only when `amount` is nil): for each candidate whose normalised name (or name+brand) is a proper word-suffix of the normalised phrase, the remaining prefix (minus a trailing "of") is the amount phrase. If exactly one candidate splits this way, treat it as tier 3 with that amount; if several, `.several`.
- Amount parsing (`amount`): parse a leading quantity: digits ("2", "1.5", "150"), unicode fractions (½ ¼ ¾ ⅓ ⅔), number words one…twelve, "a"/"an" = 1, "half"/"half a"/"a half" = 0.5, "one and a half" = 1.5, "quarter" = 0.25. The rest is the unit phrase (singularised). Units "g", "gram", "gramme" → `.grams(q)`; "ml", "millilitre", "milliliter" → `.milliliters(q)`; "kg" → grams ×1000; "l", "litre", "liter" → ml ×1000. Otherwise match the unit phrase against each serving from `ServingScaler.allServings` (normalised, parenthetical removed): serving words contain the unit words, with synonyms tbsp/tablespoon, tsp/teaspoon, oz/ounce, pc/piece. The serving's own leading quantity (default 1) divides: count = spoken / servingQuantity. An empty unit phrase with a quantity means that many of the label's own serving (first of `allServings`). Return the amount only if `ServingScaler.canScale` accepts it.
- No amount spoken: `AmountPrefill.initialAmount(lastAmount:basis:servingSizes:)`, else `.servings(1, servingName: first of allServings)` if there is one, else nil.
- Tests: test philosophy — "write a few tests, mostly integration". Test custom logic, edge cases and error conditions; no tests for trivial getters or framework behaviour; combine related scenarios.
</details>
