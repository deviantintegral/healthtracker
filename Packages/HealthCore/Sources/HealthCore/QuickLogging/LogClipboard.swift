import Foundation

// Rules for the Log's clipboard: what Copy and Cut put on it, what Paste
// takes from it and where, and when it clears. The clipboard holds only
// identifiers; HealthStore and the app map them to models.

/// Whether the clipboard's foods were copied or cut. Pasting copies
/// re-logs them; pasting cut foods moves them.
public enum LogClipboardMode: Hashable, Sendable {
    case copied
    case cut
}

/// What the Log's clipboard holds: a whole meal, or some of its foods.
public enum LogClipboardItems<ID: Hashable & Sendable>: Hashable, Sendable {
    /// A meal copied with Copy Meal. Pasting it pastes its foods as they
    /// are at the time of pasting.
    case meal(ID)
    /// Entries, in the order the Log shows them.
    case entries([ID])
}

public struct LogClipboardContent<ID: Hashable & Sendable>: Hashable, Sendable {
    public let items: LogClipboardItems<ID>
    public let mode: LogClipboardMode

    private init(items: LogClipboardItems<ID>, mode: LogClipboardMode) {
        self.items = items
        self.mode = mode
    }

    /// Copy Meal.
    public static func copying(meal: ID) -> Self {
        Self(items: .meal(meal), mode: .copied)
    }

    /// Copy on foods, or `nil` when there are none.
    public static func copying(entries: [ID]) -> Self? {
        entries.isEmpty ? nil : Self(items: .entries(entries), mode: .copied)
    }

    /// Cut on foods, or `nil` when there are none. There is no Cut Meal.
    public static func cutting(entries: [ID]) -> Self? {
        entries.isEmpty ? nil : Self(items: .entries(entries), mode: .cut)
    }

    /// The entries a paste uses, in order: the meal's entries (`mealEntries`
    /// returns them in the Log's order, or `nil` once the meal is gone), or
    /// the copied or cut entries that still exist. Paste is disabled when
    /// this is empty.
    public func entriesToPaste(mealEntries: (ID) -> [ID]?, exists: (ID) -> Bool) -> [ID] {
        switch items {
        case .meal(let meal): mealEntries(meal) ?? []
        case .entries(let entries): entries.filter(exists)
        }
    }

    /// Cut foods paste once, then leave the clipboard; copies can be
    /// pasted again.
    public var clearsAfterPaste: Bool {
        mode == .cut
    }

    /// Whether the Log shows `entry` dimmed, as cut and not yet pasted.
    public func isCut(_ entry: ID) -> Bool {
        guard mode == .cut, case .entries(let entries) = items else { return false }
        return entries.contains(entry)
    }
}

/// An entry as the clipboard's ordering sees it.
public struct LogClipboardEntry<ID: Hashable & Sendable>: Hashable, Sendable {
    public var id: ID
    public var mealType: MealType
    public var mealTimestamp: Date
    public var createdAt: Date

    public init(id: ID, mealType: MealType, mealTimestamp: Date, createdAt: Date) {
        self.id = id
        self.mealType = mealType
        self.mealTimestamp = mealTimestamp
        self.createdAt = createdAt
    }
}

/// What an Edit menu item acts on, for its title.
public enum LogClipboardSubject: Hashable, Sendable {
    /// The selected meal, as a whole.
    case meal
    /// This many selected foods.
    case foods(Int)
}

public enum LogClipboardRule {
    /// Entries in the order the Log shows them: by meal time, then meal
    /// type (as `EmptyMeals.displayOrder` orders saved meals), then logged
    /// time within a meal.
    public static func logOrder<ID>(_ entries: [LogClipboardEntry<ID>]) -> [ID] {
        let order = Dictionary(uniqueKeysWithValues: MealType.allCases.enumerated().map { ($1, $0) })
        return entries
            .sorted { ($0.mealTimestamp, order[$0.mealType]!, $0.createdAt) < ($1.mealTimestamp, order[$1.mealType]!, $1.createdAt) }
            .map(\.id)
    }

    /// The meal a selection pastes into: the one meal every selected item
    /// is in (a selected meal, or the meal of a selected food), or `nil`
    /// when nothing is selected or the selection spans meals.
    public static func pasteTarget<MealID: Hashable>(_ meals: [MealID]) -> MealID? {
        guard let first = meals.first, meals.allSatisfy({ $0 == first }) else { return nil }
        return first
    }

    /// What Copy acts on: the selected foods if any, otherwise a selected
    /// meal; `nil` when it's disabled.
    public static func copySubject(selectedEntries: Int, mealSelected: Bool) -> LogClipboardSubject? {
        if selectedEntries > 0 { return .foods(selectedEntries) }
        return mealSelected ? .meal : nil
    }

    /// What Cut acts on: only foods, never a whole meal.
    public static func cutSubject(selectedEntries: Int) -> LogClipboardSubject? {
        selectedEntries > 0 ? .foods(selectedEntries) : nil
    }
}

/// What dropping dragged foods on a meal does.
public enum LogDropAction<EntryID: Hashable & Sendable>: Hashable, Sendable {
    /// The drop changes nothing.
    case nothing
    /// Move these entries into the meal, in the order dragged.
    case move([EntryID])
    /// Copy these entries into the meal, in the order dragged.
    case copy([EntryID])
}

public enum LogDropRule {
    /// What a drop does. `entries` are the dragged foods with the meal each
    /// is in; `target` is the saved meal dropped on, or `nil` for an empty
    /// meal, which no entry is in. A move skips foods already in the target
    /// and is `.nothing` if all are; a copy applies to every food, the
    /// target's own included.
    public static func action<EntryID: Hashable & Sendable, MealID: Hashable>(
        dragging entries: [(id: EntryID, meal: MealID?)], onto target: MealID?, copying: Bool
    ) -> LogDropAction<EntryID> {
        guard !entries.isEmpty else { return .nothing }
        if copying { return .copy(entries.map(\.id)) }
        let moving = entries.filter { target == nil || $0.meal != target }.map(\.id)
        return moving.isEmpty ? .nothing : .move(moving)
    }
}
