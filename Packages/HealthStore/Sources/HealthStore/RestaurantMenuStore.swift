import Foundation
import HealthCore
import SwiftData

/// Where a menu's items were imported from.
public enum RestaurantMenuSource: Hashable, Sendable {
    /// A web page or a linked file, by its address.
    case link(String)
    /// A file the user opened, by its name.
    case file(name: String)
}

/// Why a menu can't be saved or renamed.
public enum RestaurantMenuError: Error, Equatable, Sendable {
    /// The name has nothing but whitespace.
    case emptyName
}

/// The user's saved restaurant menus. This is the only way menus are
/// written, apart from a restore or Fresh Start (`BackupRestorer`).
///
/// Nothing here saves: wrap each write in `ModelContext.edit(undoManager:_:)`.
/// No write changes a `Food`. Foods copied from a menu refer to it only by
/// `Food.menuItemID`, so they stay as they are when it changes or goes.
@MainActor
public enum RestaurantMenuStore {
    /// Inserts a new menu, even when one with this name exists; look for one
    /// with `menu(named:in:)` first. The name is trimmed.
    @discardableResult
    public static func save(
        name: String, items: [RestaurantMenuItem], source: RestaurantMenuSource, in context: ModelContext
    ) throws(RestaurantMenuError) -> RestaurantMenu {
        let menu = RestaurantMenu(name: try trimmed(name))
        context.insert(menu)
        setImported(items, from: source, in: menu)
        return menu
    }

    /// Add to Menu: merges `items` into the menu's (`RestaurantMenuMerge.adding`).
    public static func add(_ items: [RestaurantMenuItem], to menu: RestaurantMenu, source: RestaurantMenuSource) {
        setImported(RestaurantMenuMerge.adding(items, to: menu.items), from: source, in: menu)
    }

    /// Replace Menu: only `items` remain.
    public static func replace(_ items: [RestaurantMenuItem], in menu: RestaurantMenu, source: RestaurantMenuSource) {
        setImported(RestaurantMenuMerge.replacing(items), from: source, in: menu)
    }

    /// Renames the menu. The name is trimmed.
    public static func rename(_ menu: RestaurantMenu, to name: String) throws(RestaurantMenuError) {
        menu.name = try trimmed(name)
        menu.modifiedAt = .now
    }

    /// Deletes the menu and its items.
    public static func delete(_ menu: RestaurantMenu, in context: ModelContext) {
        context.delete(menu)
    }

    /// Every saved menu, by name, then oldest first.
    public static func menus(in context: ModelContext) throws -> [RestaurantMenu] {
        let descriptor = FetchDescriptor<RestaurantMenu>(
            sortBy: [SortDescriptor(\.name, comparator: .localizedStandard), SortDescriptor(\.createdAt)])
        return try context.fetch(descriptor).filter { !$0.isDeleted }
    }

    /// The menu with this name, ignoring case, accents and surrounding
    /// whitespace: the oldest, if sync has made several, so every device
    /// picks the same one.
    public static func menu(named name: String, in context: ModelContext) throws -> RestaurantMenu? {
        let wanted = folded(name)
        let oldestFirst = FetchDescriptor<RestaurantMenu>(sortBy: [SortDescriptor(\.createdAt)])
        return try context.fetch(oldestFirst).first { !$0.isDeleted && folded($0.name) == wanted }
    }

    private static func setImported(_ items: [RestaurantMenuItem], from source: RestaurantMenuSource, in menu: RestaurantMenu) {
        menu.items = items
        switch source {
        case .link(let url):
            menu.sourceURL = url
            menu.sourceFileName = nil
        case .file(let name):
            menu.sourceURL = nil
            menu.sourceFileName = name
        }
        let now = Date.now
        menu.importedAt = now
        menu.modifiedAt = now
    }

    private static func trimmed(_ name: String) throws(RestaurantMenuError) -> String {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw .emptyName }
        return name
    }

    private static func folded(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }
}
