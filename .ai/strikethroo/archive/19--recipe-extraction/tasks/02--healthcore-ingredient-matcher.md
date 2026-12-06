---
id: 2
group: "healthcore"
dependencies: [1]
status: "completed"
created: 2026-12-05
skills:
  - swift
complexity_score: 5
---
# HealthCore ingredient matcher

## Objective
Turn each parsed ingredient line into a resolved food and amount only when the match is safe; otherwise an unresolved line that carries its text, food words and parsed amount.

## Skills Required
Swift.

## Acceptance Criteria
- [ ] Generic over the food identifier, like `SpokenFoodMatcher`; candidates are the user's Foods first, then reference foods by source rank.
- [ ] Resolves only one best exact match with an amount that resolves against the food's basis, servings or portions (grams, millilitres, named portions like "1 cup", millilitre portions such as "250 ml"); no guessed densities.
- [ ] Lines the model marked unsure are never resolved.
- [ ] Tests cover automatic resolution, ambiguous matches left unresolved, reference matches with named portions, volumes left unresolved without a portion, and the "cream" vs "ice cream" trap. `swift test` in HealthCore exits 0.

## Technical Requirements
HealthCore only. Reuse `SpokenText` and `ServingScaler`.

## Input Dependencies
Task 1's `ParsedIngredientLine`.

## Output Artifacts
`IngredientMatcher`, `IngredientCandidate`, `IngredientMatch`.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration; a few meaningful tests of the matching rules and known traps.
</details>
