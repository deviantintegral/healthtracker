import Foundation

/// What the import preview lists for a draft: the foods to check, every food
/// under its heading, and what is said once for the whole menu.
public struct MenuPreview: Hashable, Sendable {
    /// A food to check before saving, and why.
    public struct Check: Hashable, Sendable {
        public let item: RestaurantMenuItem
        public let flags: [MenuItemFlag]
    }

    public struct Section: Hashable, Sendable {
        /// Nil for foods the menu lists under no heading.
        public let title: String?
        public fileprivate(set) var items: [RestaurantMenuItem]
    }

    /// In the menu's order.
    public let toCheck: [Check]
    /// In the order each heading first appears, so a heading repeated on the
    /// next page is listed once.
    public let sections: [Section]
    public let foodCount: Int
    /// Many menus print no weights, so this is counted once for the menu and
    /// never puts a food on the list to check.
    public let foodsWithoutServingWeight: Int

    public init(draft: MenuDraft) {
        self.init(items: draft.items, flags: draft.flags)
    }

    /// - Parameter flags: what to check, by item key.
    public init(items: [RestaurantMenuItem], flags: [String: [MenuItemFlag]]) {
        var toCheck: [Check] = []
        var sections: [Section] = []
        var positions: [String?: Int] = [:]
        var withoutWeight = 0
        for item in items {
            let found = flags[item.key] ?? []
            let worthChecking = found.filter { !Self.isMissingServingWeight($0) }
            if worthChecking.count < found.count { withoutWeight += 1 }
            if !worthChecking.isEmpty { toCheck.append(Check(item: item, flags: worthChecking)) }
            if let position = positions[item.section] {
                sections[position].items.append(item)
            } else {
                positions[item.section] = sections.count
                sections.append(Section(title: item.section, items: [item]))
            }
        }
        self.toCheck = toCheck
        self.sections = sections
        self.foodCount = items.count
        self.foodsWithoutServingWeight = withoutWeight
    }

    /// The flag's message, naming the nutrient where the message itself
    /// relies on being shown under its field.
    public static func reason(for flag: MenuItemFlag, energyUnit: EnergyUnit, locale: Locale = .autoupdatingCurrent) -> String {
        let message = flag.message(energyUnit: energyUnit, locale: locale)
        guard case .label(let label) = flag, case .nutrient(let nutrient) = label.field else { return message }
        switch label.reason {
        case .exceedsParent, .implausible: return "\(nutrient.name): \(message)"
        default: return message
        }
    }

    private static func isMissingServingWeight(_ flag: MenuItemFlag) -> Bool {
        if case .label(let label) = flag { label.reason == .missingServingWeight } else { false }
    }
}

/// Why an import can't be saved yet.
public enum MenuSaveBlocker: Hashable, Sendable {
    case noName, noFoods

    /// Nil when it can be saved. With no foods, that's the reason whatever
    /// the name, because naming the restaurant wouldn't help.
    public init?(name: String, foodCount: Int) {
        if foodCount == 0 {
            self = .noFoods
        } else if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            self = .noName
        } else {
            return nil
        }
    }
}
