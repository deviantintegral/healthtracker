import Testing
import HealthCore

struct SelectionMenuRuleTests {
    private func targets(_ items: Set<String>, atOpen: Set<String>, now: Set<String>) -> Set<String> {
        SelectionMenuRule.targets(of: items, selectionAtOpen: atOpen, selection: now)
    }

    @Test func aMenuOnTheSelectionActsOnAllOfIt() {
        #expect(targets(["yogurt", "salad"], atOpen: ["yogurt", "salad"], now: ["yogurt", "salad"]) == ["yogurt", "salad"])
        #expect(targets(["yogurt"], atOpen: ["yogurt"], now: ["yogurt"]) == ["yogurt"])
    }

    /// Issue #425: the click's deselection arrives after the menu opened.
    @Test func rowsDeselectedUnderAnOpenMenuAreLeftOut() {
        #expect(targets(["yogurt", "salad"], atOpen: ["yogurt", "salad"], now: ["yogurt"]) == ["yogurt"])
        #expect(targets(["yogurt", "salad"], atOpen: ["yogurt", "salad"], now: []).isEmpty)
        // A row selected since isn't one the menu opened on.
        #expect(targets(["yogurt"], atOpen: ["yogurt"], now: ["yogurt", "soup"]) == ["yogurt"])
    }

    @Test func aMenuOnARowOutsideTheSelectionKeepsItsRow() {
        #expect(targets(["soup"], atOpen: ["yogurt", "salad"], now: ["yogurt", "salad"]) == ["soup"])
        #expect(targets(["soup"], atOpen: ["yogurt", "salad"], now: ["yogurt"]) == ["soup"])
        #expect(targets(["soup"], atOpen: [], now: []) == ["soup"])
    }
}
