import Foundation

/// Text rules for the Add Food dialog: where it logs to, and how big a
/// search is.
public enum AddFoodText {
    /// Where Add Food logs to: the meal's type and the day, "Lunch · Today",
    /// "Dinner · Yesterday" or "Breakfast · Tue, Dec 15". The year is added
    /// only when `day` isn't in `today`'s year.
    public static func destination(mealType: MealType, day: LoggedDay, today: LoggedDay, locale: Locale = .current) -> String {
        "\(mealType.name) · \(dayText(day, today: today, locale: locale))"
    }

    /// "Today", "Yesterday", or the abbreviated weekday, month and day,
    /// with the year outside `today`'s year.
    static func dayText(_ day: LoggedDay, today: LoggedDay, locale: Locale) -> String {
        if day == today { return "Today" }
        if day == today.adding(days: -1) { return "Yesterday" }
        let utc = TimeZone(identifier: "UTC")!
        var style = Date.FormatStyle(locale: locale, timeZone: utc).weekday(.abbreviated).month(.abbreviated).day()
        if day.year != today.year {
            style = style.year()
        }
        return day.start(in: utc).formatted(style)
    }

    /// A catalogue's size for "12,000+ Reference Foods": rounded down to
    /// the thousand, with "+" when that dropped anything. Under 1,000 it's
    /// the exact number.
    public static func catalogueCount(_ count: Int, locale: Locale = .current) -> String {
        guard count >= 1000 else { return count.formatted(.number.locale(locale)) }
        let thousands = count / 1000 * 1000
        let text = thousands.formatted(.number.locale(locale))
        return thousands == count ? text : "\(text)+"
    }
}
