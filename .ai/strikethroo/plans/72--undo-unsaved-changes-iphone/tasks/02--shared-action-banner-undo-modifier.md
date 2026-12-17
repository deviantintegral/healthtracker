---
id: 2
group: "banner"
dependencies: [1]
status: "pending"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 5
execution_profile: "demanding"
---
# Shared ActionBanner and undo banner modifier

## Objective
Build the one banner component every screen uses (`ActionBanner`), the iOS-only `.undoBanner` modifier that drives it from an `UndoManager` through `UndoOffer`, and move the Log's `LogAgainBanner` onto `ActionBanner`.

## Skills Required
SwiftUI (iOS and macOS), Foundation `UndoManager` notifications.

## Acceptance Criteria
- [ ] First check `main`: if plan 70 already built `ActionBanner`, reuse it and only add what's missing below.
- [ ] `HealthTracker/Shared/ActionBanner.swift`: icon + message, one prominent action button, icon-only Dismiss with a VoiceOver label ("Dismiss"), configurable accessibility identifiers; shown in a bottom `safeAreaInset`; posts `AccessibilityNotification.Announcement` with its message when it appears.
- [ ] `HealthTracker/Shared/UndoBanner.swift`: `.undoBanner(_ offer: Binding<UndoOffer<String>>, undoManager: UndoManager?)` on iOS (no-op on macOS) plus a helper that offers after an edit only when `undoManager.groupingLevel > 0 && undoManager.canUndo`, passing `expectsOwnGroupClose: true` (else no offer). It observes `NSUndoManagerDidCloseUndoGroup`, `NSUndoManagerDidUndoChange` and `NSUndoManagerDidRedoChange` for that manager and calls `onDisappear` → `screenLeft()`. Undo button: "Undo", calls `undoTapped()` then `undoManager.undo()`.
- [ ] `LogAgainBanner` in `LogView.swift` is built on `ActionBanner`, keeping identifiers `log-again-confirmation`, `log-again-show-today`, `log-again-dismiss` and its no-time-out behaviour.
- [ ] Mac VM: `scripts/mac-vm/run.sh build` passes with no warnings (exit 75 = no VM: say so and rely on CI).

## Technical Requirements
- iOS has no Edit menu; the banner is the only visible undo. The Mac shows no Undo banner (Log Again still shows on both).
- Undo must use the same manager the edit used through `ModelContext.edit(undoManager:_:)`; never set `ModelContext.undoManager`.
- Accessibility identifiers for the Undo banner: `undo-banner`, `undo-banner-undo`, `undo-banner-dismiss`.

## Input Dependencies
Task 1's `UndoOffer`.

## Output Artifacts
`ActionBanner`, `.undoBanner` and the offer helper, used by tasks 3 and 4 (and plan 70).

## Implementation Notes
<details>
- Copy the capsule styling from the existing `LogAgainBanner` (`LogView.swift`, near line 1287): `.regularMaterial` capsule, shadow, `.accessibilityElement(children: .contain)`.
- Notifications: `NotificationCenter.default.publisher(for: .NSUndoManagerDidCloseUndoGroup, object: undoManager)` (and the other two) in `.onReceive`, guarded `#if os(iOS)`.
- Give the Dismiss button a 44-point target (`.frame(minWidth: 44, minHeight: 44).contentShape(.rect)`).
- Keep the modifier small; each screen owns its `@State var undoOffer = UndoOffer<String>()`. When a screen also shows Log Again, only one banner shows: a new undo offer clears the Log Again confirmation and vice versa (handled in task 3 for the Log).
- The plan's "Shared banner and its hide rule" section is the specification.
</details>
