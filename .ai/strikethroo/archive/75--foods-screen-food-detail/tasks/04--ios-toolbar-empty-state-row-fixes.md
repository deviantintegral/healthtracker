---
id: 4
group: "foods-list"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 4
execution_profile: "standard-implementation"
---
# iOS Foods toolbar, empty state, Add to My Foods and recipe rows

## Objective
Replace the iOS Foods toolbar with Scan Food and a "+" menu plus Edit and a filter menu, give No Foods its Scan Food and New Food buttons, make the reference sheet's Add to My Foods close and select the copy (B18), and make recipe row subtitles wrap as one sentence (B19) (plan 75, "iOS toolbar and empty state" and "Small fixes").

## Skills Required
SwiftUI toolbars, menus and list rows.

## Acceptance Criteria
- [ ] Under `#if os(iOS)`: trailing Scan Food (`scan-food`, keeps `.screenTip(FoodsTip.init)`) then a plain `Menu` "Add" with `plus` (`foods-add-menu`) holding New Food (`add-food`), New Recipe (`add-recipe`), a divider, "Import Recipe From a Link or Photos…" (`import-recipe-link-or-photos`) and "Import Recipe File…" (`import-recipe-file`). Leading: `EditButton` (`foods-edit`) and a filter `Menu` "Filter" (`foods-favorites-filter`, `line.3.horizontal.decrease.circle`, `.fill` while `favoritesOnly`) with a picker All Foods / Favourites bound to the `favoritesOnly` scene storage, hidden while editing. The bottom-bar Merge stays.
- [ ] The macOS toolbar is byte-for-byte unchanged in behaviour (its buttons and star toggle in their current order).
- [ ] The No Foods `ContentUnavailableView` gets `actions:` Scan Food (`foods-empty-scan-food`, `sheet = .scan(images: [], choosesFiles: false)`; on macOS the same as the toolbar's) and New Food (`foods-empty-new-food`, `sheet = .new(FoodDraft())`), on every platform.
- [ ] `.reference` sheet case: Add to My Foods calls `addToMyFoods([reference])` and sets `sheet = nil`; it no longer opens `.editFood`. The copy's name is unchanged.
- [ ] `FoodRow`'s subtitle is one `Text` (concatenated or one localized string) with the recipe icon inline and hidden from VoiceOver; the row keeps "Rated N of 5" for VoiceOver; it wraps as a sentence at accessibility sizes.
- [ ] `.observes(sheet == nil)` still covers every new button; the comment listing toolbar buttons is updated.
- [ ] App code can't be built on Linux: say so.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Foods/FoodsView.swift` only (toolbar ~247-301, overlay ~224-245, `.reference` case ~369-375, `FoodRow` ~798-844). Warning-free.

## Input Dependencies
None. Tasks 3 and 5 edit `FoodsView.swift` after this one.

## Output Artifacts
New iOS toolbar identifiers (`foods-add-menu`, filter menu), empty-state buttons. Tasks 6 and 7 test them.

## Implementation Notes
<details>
- Keep the toolbar comments that explain why (overflow into More, menu without primary action) where they still apply; delete ones that no longer do.
- `Image(systemName:)` can be interpolated into `Text` (`Text("\(Image(systemName: "fork.knife")) …")`); hide it from VoiceOver by giving the combined row an explicit `.accessibilityLabel` if needed, as the existing row already uses `.accessibilityElement(children: .combine)`.
- Plan 80 will add a Settings gear on the trailing edge; don't add it here.
</details>
