import Foundation
import Testing
import HealthCore

struct LogClipboardTests {
    private let mealEntries = ["lunch": ["bread", "peanut butter", "coffee"]]

    private func paste(_ content: LogClipboardContent<String>, existing: Set<String> = ["bread", "peanut butter", "coffee", "banana", "oats"]) -> [String] {
        content.entriesToPaste(mealEntries: { mealEntries[$0] }, exists: existing.contains)
    }

    @Test func aCopiedMealPastesItsEntriesAndStays() {
        let content = LogClipboardContent.copying(meal: "lunch")
        #expect(paste(content) == ["bread", "peanut butter", "coffee"])
        #expect(!content.clearsAfterPaste)
        #expect(!content.isCut("bread"))
        // Deleted since it was copied: nothing to paste, so Paste is disabled.
        #expect(paste(.copying(meal: "dinner")).isEmpty)
    }

    @Test func copiedEntriesPasteInOrderSkippingDeletedOnes() throws {
        let content = try #require(LogClipboardContent.copying(entries: ["oats", "banana", "coffee"]))
        #expect(paste(content) == ["oats", "banana", "coffee"])
        #expect(paste(content, existing: ["coffee"]) == ["coffee"])
        #expect(paste(content, existing: []).isEmpty)
        #expect(!content.clearsAfterPaste)
        #expect(LogClipboardContent<String>.copying(entries: []) == nil)
    }

    @Test func cutEntriesShowAsCutAndClearAfterOnePaste() throws {
        let content = try #require(LogClipboardContent.cutting(entries: ["banana"]))
        #expect(content.mode == .cut)
        #expect(content.isCut("banana"))
        #expect(!content.isCut("oats"))
        #expect(content.clearsAfterPaste)
        #expect(LogClipboardContent<String>.cutting(entries: []) == nil)
    }

    @Test func entriesAreOrderedAsTheLogShowsThem() {
        let morning = Date(timeIntervalSince1970: 1_000)
        let noon = Date(timeIntervalSince1970: 5_000)
        func entry(_ id: String, _ type: MealType, meal: Date, created: TimeInterval) -> LogClipboardEntry<String> {
            LogClipboardEntry(id: id, mealType: type, mealTimestamp: meal, createdAt: Date(timeIntervalSince1970: created))
        }
        let order = LogClipboardRule.logOrder([
            entry("snack", .snack, meal: morning, created: 1),
            entry("coffee", .lunch, meal: noon, created: 30),
            entry("banana", .breakfast, meal: morning, created: 20),
            entry("bread", .lunch, meal: noon, created: 10),
            entry("oats", .breakfast, meal: morning, created: 5),
        ])
        #expect(order == ["oats", "banana", "bread", "coffee", "snack"])
    }

    @Test func aSelectionPastesOnlyIntoTheOneMealItIsIn() {
        #expect(LogClipboardRule.pasteTarget(["lunch", "lunch"]) == "lunch")
        #expect(LogClipboardRule.pasteTarget(["lunch", "dinner"]) == nil)
        #expect(LogClipboardRule.pasteTarget([String]()) == nil)
    }

    @Test func editMenuSubjects() {
        #expect(LogClipboardRule.copySubject(selectedEntries: 2, mealSelected: true) == .foods(2))
        #expect(LogClipboardRule.copySubject(selectedEntries: 0, mealSelected: true) == .meal)
        #expect(LogClipboardRule.copySubject(selectedEntries: 0, mealSelected: false) == nil)
        #expect(LogClipboardRule.cutSubject(selectedEntries: 1) == .foods(1))
        #expect(LogClipboardRule.cutSubject(selectedEntries: 0) == nil)
    }
}
