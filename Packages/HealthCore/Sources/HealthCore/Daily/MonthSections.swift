import Foundation

/// A list's items grouped under month headers ("December 2026"), as the
/// Weight history shows them.
public struct MonthSection<Item>: Identifiable {
    public let year: Int
    public let month: Int
    /// The month and year, for example "December 2026".
    public let title: String
    /// The section's items, in the order given.
    public let items: [Item]

    /// Year and month, for example 202612.
    public var id: Int { year * 100 + month }
}

extension MonthSection: Equatable where Item: Equatable {}
extension MonthSection: Sendable where Item: Sendable {}

public enum MonthSections {
    /// Groups `items` by the month of `date(item)` in `timeZone`, newest
    /// month first, keeping the given order inside each month.
    public static func group<Item>(
        _ items: [Item],
        date: (Item) -> Date,
        timeZone: TimeZone = .current,
        locale: Locale = .current
    ) -> [MonthSection<Item>] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        var order: [Int] = []
        var grouped: [Int: (start: Date, items: [Item])] = [:]
        for item in items {
            let components = calendar.dateComponents([.year, .month], from: date(item))
            let key = (components.year ?? 0) * 100 + (components.month ?? 0)
            if grouped[key] == nil {
                order.append(key)
                grouped[key] = (calendar.date(from: components) ?? date(item), [])
            }
            grouped[key]?.items.append(item)
        }
        let style = Date.FormatStyle(locale: locale, timeZone: timeZone).month(.wide).year()
        return order.sorted(by: >).compactMap { key in
            guard let group = grouped[key] else { return nil }
            return MonthSection(year: key / 100, month: key % 100, title: group.start.formatted(style), items: group.items)
        }
    }
}
