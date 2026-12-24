---
id: 2
group: "food-form"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 5
complexity_notes: "Focus wiring between NumberField's own FocusState and the form's is the risky part; the rest is layout."
execution_profile: "standard-implementation"
---
# Food form keyboard navigation, labelled rows and prompts

## Objective
Let the user move through every food form field from the keyboard (Previous, Next, Done on iPhone and iPad; Return on single-line fields), and make every field say what it is: labelled rows for Name, Brand, Notes and Serving Name, and neutral prompts on number fields (plan 73, B2 and B6).

## Skills Required
SwiftUI forms and focus.

## Acceptance Criteria
- [ ] `NumberField` gains an opt-in to join a parent's focus (a binding plus the field's identity) that also turns off its own Done toolbar, and a `prompt` separate from `title` (title stays the VoiceOver label). Callers that don't opt in behave exactly as before (default prompt stays the title).
- [ ] `FoodForm` owns one focus enum and builds the ordered chain from what's on screen: Name, Brand, Notes, then per-serving only Serving Name, Serving Weight, Serving Volume, then the shown nutrient fields in form order. Other Serving Sizes is not in the chain and is not otherwise changed (plan 68 owns it).
- [ ] iOS only: one keyboard toolbar with Previous (`keyboard-previous`), Next (`keyboard-next`), both icon buttons labelled "Previous Field"/"Next Field", and Done (`keyboard-done`); Previous disabled on the first field, Next on the last. Select-all on focus still works.
- [ ] Name, Brand and Serving Name use `.submitLabel(.next)` and move to the next field on Return. Notes stays multi-line.
- [ ] Name, Brand, Notes, Serving Name are `LabeledContent` rows with prompts "Required", "Optional", "Optional", "1 cup (250 ml)". Identifiers unchanged (`food-name` etc.).
- [ ] Weight and volume number fields show "Optional"; nutrient fields show no prompt.
- [ ] macOS: no keyboard toolbar; Tab order still works and Return still triggers Save.
- [ ] `scripts/mac-vm/run.sh build` reports no warnings (exit 75 = no VM; leave it to CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Shared/NumberField.swift`, `HealthTracker/Foods/FoodForm.swift`. `@FocusState`, `.focused(_:equals:)`, `ToolbarItemGroup(placement: .keyboard)`, `.submitLabel`, `.onSubmit`.

## Input Dependencies
None. Task 3 adds More Nutrients fields to this chain.

## Output Artifacts
Focus enum and chain in `FoodForm` that task 3 extends; `NumberField` opt-in API.

## Implementation Notes
<details>
- Apply the parent's `.focused($binding, equals: id)` on the inner `TextField` inside `NumberField` (alongside or replacing its own `$isFocused`), so both reflect the same field. When the parent binding is given, derive "is focused" from it for select-all and skip NumberField's own `.toolbar`.
- Focus enum suggestion: `enum FoodFormField: Hashable { case name, brand, notes, servingName, servingGrams, servingMilliliters, nutrient(Nutrient) }`.
- The chain is a computed `[FoodFormField]` from `draft.basisKind` and the shown nutrients (for now all `Nutrient.allCases`; task 3 narrows it).
- Put the keyboard toolbar on the `Form` once, shown only while focus is non-nil.
- If Next to an off-screen field leaves it under the keyboard, wrap in `ScrollViewReader` and scroll to the field's id on focus change.
- `docs/ui-text.md`: title case for labels, Canadian English; prompts are short words.
- Don't touch Cancel, `interactiveDismissDisabled` (plan 72), the photo inspector or Possible Duplicate.
</details>
