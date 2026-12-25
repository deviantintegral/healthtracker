---
id: 14
group: "import-ui"
dependencies: [12, 16]
status: "completed"
created: 2026-12-24
skills:
  - swiftui
  - app-configuration
complexity_score: 4
execution_profile: "standard-implementation"
---
# Entry points: menu command, Foods, opened and dropped PDFs

## Objective
Make the import reachable: the Mac's File menu command with its shortcut, the Foods add menu, a PDF opened in or shared to the app, and a PDF dropped on the Mac's Foods window.

## Skills Required
SwiftUI commands, sheets and drop handling on iOS and macOS, plus `Info.plist` document types and the app's opened-file routing.

## Acceptance Criteria
- [x] File > Import Restaurant Menu… (⌥⌘O) is added beside Import Recipe File… in `NewItemCommands.swift`; it acts on the frontmost window, switches to Foods and opens `RestaurantImportSheet`. `grep -rn "keyboardShortcut" HealthTracker | grep -i '"o"'` shows no other command using ⌥⌘O.
- [x] The Foods add menu has Import Restaurant Menu… next to the Import Recipe items, on iPhone, iPad and Mac. `FoodsView`'s sheet enum has a case for the import (optionally carrying a PDF URL, a link, or a restaurant to update), and the view reads the presentation state in its body as CLAUDE.md requires.
- [x] `HealthTracker/Info.plist` has a third `CFBundleDocumentTypes` entry for `com.adobe.pdf` with role Viewer and rank Alternate, and stays preprocessor-safe (no odd apostrophe count on a line, no line starting with `#`, no `/*`, no trailing backslash).
- [x] `OpenedFile` gains a case for a nutrition PDF, recognised by type or by a `.pdf` extension with a `%PDF` start; `RootView.route` selects Foods and passes the URL on; `FoodsView` opens the import sheet with it once no other sheet is up, as `receiveOpenedRecipe` does; the iOS Inbox copy is retained and released as recipe files are.
- [x] On the Mac, a PDF file dropped on the Foods window opens the import sheet with that file, and an image dropped there still starts Scan Food as before.
- [x] Two windows: the command opens the sheet only in the frontmost window, and an opened PDF goes to one window.
- [x] Verification: `scripts/mac-vm/run.sh build` passes with no warnings (exit 75: say so); `plutil -lint` is not available on Linux, so check the plist with `python3 -c "import plistlib,sys; plistlib.load(open('HealthTracker/Info.plist','rb'))"` and confirm it prints nothing.
- [x] Layout defects earlier tasks saw in the new screens are fixed (this task is the first that can open them from the app): in the preview on the Mac, the "Apple Intelligence isn’t available…" footer is cut off after one line and an empty row shows under the food count; on iPhone the sheet's title is cut to "Import Re…" beside Save Restaurant, and "Check Nutrition" is cut off between Cancel and Add to My Foods in the Foods confirmation sheet. Fix each so the full text shows at the default text size on an iPhone and in the Mac sheet (for the titles, follow how other sheets in the app with a long title and a text button handle it), without changing any identifier.
- [x] The sheet's completion shows the `UndoOffer` it is given with `.undoBanner` on the window's undo manager (iOS), and after a save the Foods search's Restaurant Foods section finds the new menu's foods without reopening the screen.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- App code can't be built in the Linux VM. Build and test on a Mac VM (`scripts/mac-vm/run.sh`, `docs/mac-vm.md`); exit 75 means no VM was available: say so and let CI check it. Never claim unbuilt code works.
- SwiftUI plus Apple frameworks only. Mac rules: every feature has a menu command with a shortcut, works with undo and in several windows. A view whose toolbar button presents a sheet reads the presentation state in its body (`.observes(sheet == nil)`, issue #34).
- User edits go through `ModelContext.edit(undoManager:_:)`; never set `ModelContext.undoManager`.
- The glossary says "food", never "item" or "product", in anything a person reads.
- Read `HealthTracker/Backup/OpenedFiles.swift`, `HealthTracker/App/RootView.swift` (`route`, `openedRecipe`), `HealthTracker/Foods/FoodsView.swift` (`receiveOpenedRecipe`, the `sheet` enum, the Import Recipe menu, `.importsImages`), `HealthTracker/App/NewItemCommands.swift` and `HealthTracker/Scanning/ImageImport.swift` first, and follow each pattern exactly.
- No new type declaration is needed for PDF: it is a system type. Don't claim ownership of PDFs (rank Alternate).

## Input Dependencies
Task 12 (`RestaurantImportSheet`); task 16 only so that edits to `FoodsView.swift` don't overlap.

## Output Artifacts
The import is reachable from every entry point; task 17 adds the Restaurants list, task 18 the UI tests.

## Implementation Notes
<details>

Read `CLAUDE.md` first; its rules bind this task. Plan: `.ai/strikethroo/plans/90--restaurant-menu-import/plan-90--restaurant-menu-import.md`. UI and spoken text follows `docs/ui-text.md` (curly apostrophes, one … character, Title Case for buttons). CI fails on any build warning.

- Menu commands here reach a window through focused values; copy how Import Recipe… does it, including how it is disabled when no window can take it.
- For UI tests, look at how `RecipeSharingTests` and `BackupUITests` deliver a file without a file picker (a launch argument handled in the app). Add the equivalent for a PDF only if task 18 will need it; the stub `.pdf` link already covers the PDF reading path, so the opened-file route may be tested with a small launch argument that calls `route` with a sample PDF written to the app's temporary folder. Say in your report what you added.
- The plist is run through the C preprocessor: keep the new entry's strings free of apostrophes.
- Keep the diff in `FoodsView.swift` small and local; later tasks edit the same file.

</details>
