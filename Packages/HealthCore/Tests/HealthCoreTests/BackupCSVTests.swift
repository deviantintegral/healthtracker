import Foundation
import Testing
@testable import HealthCore

struct BackupCSVTests {
    private func date(_ iso: String) -> Date {
        try! Date(iso, strategy: .iso8601)
    }

    private func lines(_ csv: String) -> [String] {
        #expect(csv.hasSuffix("\r\n"))
        return csv.components(separatedBy: "\r\n").dropLast().map { $0 }
    }

    @Test func theFoodLogHasOneRowPerEntryWithScaledNutrientsInCatalogueOrder() {
        let half = ServingSize(name: "1/2 cup", grams: 40)
        let backup = HealthBackup(meals: [
            HealthBackup.Meal(
                timestamp: date("2026-11-02T12:30:00Z"), timeZone: "America/Toronto", mealType: "breakfast",
                entries: [
                    HealthBackup.FoodEntry(
                        name: "Large Flake Oats", brand: "Quaker", amount: .servings(1.5, servingName: "1/2 cup"),
                        labelBasis: .serving(half), labelNutrients: NutrientValues([.energy: 150, .sodium: 0, .vitaminA: 3.333]),
                        createdAt: date("2026-11-02T12:32:00Z")
                    ),
                    HealthBackup.FoodEntry(
                        name: "Blueberries\nwild", amount: .servings(1, servingName: ""), labelBasis: .serving(ServingSize(name: "")),
                        labelNutrients: NutrientValues([.energy: 40]), createdAt: date("2026-11-02T12:31:00Z")
                    ),
                ]
            ),
            HealthBackup.Meal(timestamp: date("2026-11-03T12:00:00Z"), timeZone: "America/Toronto", mealType: "lunch", entries: []),
        ])

        let rows = lines(BackupCSV.foodLog(backup))
        let nutrientHeaders = Nutrient.allCases.map { "\($0.name) (\($0.unit.rawValue))" }.joined(separator: ",")
        #expect(rows[0] == "Date,Time,Time Zone,Meal,Food,Brand,Amount,Unit," + nutrientHeaders)
        #expect(rows[0].contains("Energy (kcal),Fat (g)"))
        #expect(rows[0].contains("Sodium (mg)"))
        #expect(rows[0].contains("Vitamin A (µg)"))
        // The empty lunch gives no row.
        #expect(rows.count == 3)

        let empties = { (count: Int) in String(repeating: ",", count: count) }
        let others = Nutrient.allCases.count
        // Breakfast, in entry order; a quoted multi-line name.
        #expect(rows[1] == "2026-11-02,07:30,America/Toronto,Breakfast,\"Blueberries\nwild\",,1,serving,40" + empties(others - 1))
        // 1.5 servings: energy 225, sodium a known 0, vitamin A rounded;
        // unknown nutrients stay empty.
        let oats = rows[2].components(separatedBy: ",")
        #expect(oats.prefix(8) == ["2026-11-02", "07:30", "America/Toronto", "Breakfast", "Large Flake Oats", "Quaker", "1.5", "1/2 cup"])
        let values = Array(oats.dropFirst(8))
        #expect(values.count == others)
        #expect(values[Nutrient.allCases.firstIndex(of: .energy)!] == "225")
        #expect(values[Nutrient.allCases.firstIndex(of: .sodium)!] == "0")
        #expect(values[Nutrient.allCases.firstIndex(of: .vitaminA)!] == "5")
        #expect(values[Nutrient.allCases.firstIndex(of: .protein)!] == "")
    }

    @Test func quotesAndDecimalsInAFoodRow() {
        let backup = HealthBackup(meals: [
            HealthBackup.Meal(
                timestamp: date("2026-11-02T23:15:00Z"), timeZone: "America/Toronto", mealType: "dinner",
                entries: [HealthBackup.FoodEntry(
                    name: "Pasta, \"Rigatoni\"", brand: "Barilla", amount: .grams(125), labelBasis: .per100Grams,
                    labelNutrients: NutrientValues([.energy: 358.4, .protein: 12.5])
                )]
            ),
        ])
        let row = lines(BackupCSV.foodLog(backup))[1]
        #expect(row.hasPrefix("2026-11-02,18:15,America/Toronto,Dinner,\"Pasta, \"\"Rigatoni\"\"\",Barilla,125,g,448,"))
        #expect(row.contains(",15.63,"))
    }

    @Test func weightsUseTheExportingTimeZoneAndNameTheSource() {
        let backup = HealthBackup(weights: [
            HealthBackup.Weight(timestamp: date("2026-11-03T11:40:00Z"), kilograms: 72.1, origin: "health", healthSourceName: "Smart Scale"),
            HealthBackup.Weight(timestamp: date("2026-11-02T11:45:00Z"), kilograms: 72.456, note: "After run, tired", origin: "app"),
        ])
        let rows = lines(BackupCSV.weights(backup, timeZone: TimeZone(identifier: "Europe/Paris")!))
        #expect(rows == [
            "Date,Time,Time Zone,Weight (kg),Note,Source",
            "2026-11-02,12:45,Europe/Paris,72.46,\"After run, tired\",HealthTracker",
            "2026-11-03,12:40,Europe/Paris,72.1,,Smart Scale",
        ])
    }

    @Test func numbersAreLocaleIndependent() {
        #expect(BackupCSV.number(0) == "0")
        #expect(BackupCSV.number(1234.5) == "1234.5")
        #expect(BackupCSV.number(0.05) == "0.05")
        #expect(BackupCSV.number(2.999) == "3")
        #expect(BackupCSV.number(-1.25) == "-1.25")
        #expect(BackupCSV.number(-0.001) == "0")
        // Beyond Int64 hundredths, whole numbers instead of a crash.
        #expect(BackupCSV.number(1e30) == "1000000000000000019884624838656")
        #expect(BackupCSV.number(-1e20) == "-100000000000000000000")
        #expect(BackupCSV.number(.infinity) == "")
    }
}
