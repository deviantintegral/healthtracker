import Foundation

/// Spreadsheet exports of a backup: the food log and the weight history.
///
/// Files are RFC 4180 CSV in UTF-8 with CRLF line ends. Numbers always use
/// `.` as the decimal separator and fixed metric units named in the header,
/// whatever the device's locale or display units, so files from any device
/// read the same in every spreadsheet. CSV is export-only.
public enum BackupCSV {
    /// One row per food entry, in meal-time order. The date, time and time
    /// zone are the meal's own. Nutrient columns follow the `Nutrient`
    /// catalogue, scaled to the amount eaten; an unknown value is an empty
    /// cell, never zero. Meals without entries produce no rows.
    public static func foodLog(_ backup: HealthBackup) -> String {
        var rows: [[String]] = [
            ["Date", "Time", "Time Zone", "Meal", "Food", "Brand", "Amount", "Unit"]
                + Nutrient.allCases.map { "\($0.name) (\($0.unit.rawValue))" },
        ]
        let meals = backup.meals.enumerated().sorted {
            ($0.element.timestamp ?? .distantPast, $0.offset) < ($1.element.timestamp ?? .distantPast, $1.offset)
        }.map(\.element)
        for meal in meals {
            let zone = meal.timeZone.flatMap(TimeZone.init(identifier:)) ?? TimeZone(identifier: "UTC")!
            let (day, time) = meal.timestamp.map { dateAndTime($0, in: zone) } ?? ("", "")
            let mealName = meal.mealType.flatMap(MealType.init(rawValue:))?.name ?? meal.mealType ?? ""
            let entries = (meal.entries ?? []).enumerated().sorted {
                ($0.element.createdAt ?? .distantPast, $0.offset) < ($1.element.createdAt ?? .distantPast, $1.offset)
            }.map(\.element)
            for entry in entries {
                let (amount, unit) = amountAndUnit(entry.amount)
                let nutrients = entry.nutrientsEaten
                rows.append(
                    [day, time, zone.identifier, mealName, entry.name ?? "", entry.brand ?? "", amount, unit]
                        + Nutrient.allCases.map { nutrients?[$0].map(number) ?? "" }
                )
            }
        }
        return csv(rows)
    }

    /// One row per weight, oldest first. `WeightEntry` stores no time zone,
    /// so dates and times are in `timeZone` (the exporting device's), which
    /// a column records.
    public static func weights(_ backup: HealthBackup, timeZone: TimeZone) -> String {
        var rows: [[String]] = [["Date", "Time", "Time Zone", "Weight (kg)", "Note", "Source"]]
        let weights = backup.weights.enumerated().sorted {
            ($0.element.timestamp ?? .distantPast, $0.offset) < ($1.element.timestamp ?? .distantPast, $1.offset)
        }.map(\.element)
        for weight in weights {
            let (day, time) = weight.timestamp.map { dateAndTime($0, in: timeZone) } ?? ("", "")
            let source = weight.origin == "health" ? (weight.healthSourceName ?? "Apple Health") : "HealthTracker"
            rows.append([day, time, timeZone.identifier, weight.kilograms.map(number) ?? "", weight.note ?? "", source])
        }
        return csv(rows)
    }

    // MARK: Formatting

    /// RFC 4180: fields holding a comma, quote or line break are quoted, and
    /// quotes inside are doubled. Lines end in CRLF.
    static func csv(_ rows: [[String]]) -> String {
        rows.map { $0.map(field).joined(separator: ",") + "\r\n" }.joined()
    }

    static func field(_ value: String) -> String {
        guard value.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == "\r" }) else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    /// Up to two decimals, trailing zeros trimmed, `.` as the separator.
    static func number(_ value: Double) -> String {
        let hundredths = (value * 100).rounded()
        guard hundredths.isFinite else { return "" }
        // Too large for Int64 hundredths; decimals don't matter at this size.
        guard abs(hundredths) < 1e17 else { return String(format: "%.0f", value) }
        let negative = hundredths < 0
        let magnitude = Int64(abs(hundredths))
        let whole = magnitude / 100
        let fraction = magnitude % 100
        var text = String(whole)
        if fraction != 0 {
            let digits = fraction % 10 == 0 ? String(fraction / 10) : (fraction < 10 ? "0\(fraction)" : String(fraction))
            text += "." + digits
        }
        return negative && magnitude != 0 ? "-" + text : text
    }

    private static func dateAndTime(_ date: Date, in timeZone: TimeZone) -> (String, String) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let day = String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
        let time = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
        return (day, time)
    }

    private static func amountAndUnit(_ amount: EntryAmount?) -> (String, String) {
        switch amount {
        case .servings(let count, let servingName)?:
            return (number(count), servingName.isEmpty ? "serving" : servingName)
        case .grams(let grams)?:
            return (number(grams), "g")
        case .milliliters(let milliliters)?:
            return (number(milliliters), "ml")
        case nil:
            return ("", "")
        }
    }
}
