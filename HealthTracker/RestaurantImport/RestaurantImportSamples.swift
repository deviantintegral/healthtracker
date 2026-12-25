import CoreGraphics
import Foundation
import HealthCore

/// The restaurant menu stub mode (`-stub-label-scanner`) uses in place of the
/// network, so UI tests read a page and a PDF without one. Written for
/// HealthTracker: the restaurant, its dishes and their values are invented.
@MainActor
enum RestaurantImportSamples {
    static let name = "Juniper Lane Grill"

    private struct Section {
        var title: String
        /// Each food's name, then a value for every other column.
        var foods: [[String]]
    }

    /// Each header's lines. No rule knows "Roughage", so its column is one to
    /// guess or leave out.
    private static let header = [
        ["Menu Item"], ["Serving", "Size (g)"], ["Calories"], ["Fat", "(g)"], ["Saturated", "Fat (g)"],
        ["Cholesterol", "(mg)"], ["Sodium", "(mg)"], ["Carbohydrate", "(g)"], ["Roughage", "(g)"],
        ["Sugars", "(g)"], ["Protein", "(g)"],
    ]

    /// Market Greens with Tofu states fewer calories than its fat,
    /// carbohydrate and protein add up to, so the preview flags it.
    private static let sections = [
        Section(title: "Starters", foods: [
            ["Charred Corn Chowder", "320", "310", "15", "8", "40", "890", "36", "4", "9", "9"],
            ["Crispy Pickle Spears", "160", "330", "19", "2.5", "10", "1240", "34", "3", "3", "6"],
            ["Warm Olive Flatbread", "210", "470", "21", "6", "20", "980", "56", "4", "3", "14"],
            ["Maple Chili Cauliflower", "230", "290", "14", "1.5", "0", "760", "36", "6", "15", "6"],
        ]),
        Section(title: "Mains", foods: [
            ["Lane Smash Burger", "290", "680", "38", "15", "120", "1090", "46", "3", "9", "38"],
            ["Buttermilk Chicken Sandwich", "310", "720", "35", "7", "95", "1420", "66", "3", "8", "35"],
            ["Miso Butter Salmon Bowl", "440", "650", "27", "7", "85", "1130", "66", "5", "10", "36"],
            ["Roasted Squash Risotto", "380", "590", "23", "11", "50", "1010", "80", "5", "8", "15"],
            ["Braised Short Rib Pasta", "460", "860", "41", "17", "135", "1360", "74", "5", "9", "46"],
            ["Market Greens with Tofu", "350", "250", "29", "4", "0", "680", "33", "9", "12", "22"],
        ]),
        Section(title: "Desserts", foods: [
            ["Sticky Date Cake", "150", "480", "20", "12", "75", "390", "72", "2", "52", "5"],
            ["Dark Chocolate Tart", "120", "430", "27", "16", "60", "210", "43", "4", "30", "6"],
            ["Lemon Yogurt Cup", "170", "210", "6", "3.5", "20", "95", "31", "1", "27", "8"],
            ["Oat and Pear Crumble", "200", "370", "14", "8", "30", "180", "58", "6", "33", "5"],
        ]),
    ]

    /// The menu as an import saves it, for `-seed-restaurant-menu`.
    static var menuItems: [RestaurantMenuItem] {
        // The columns after the name and serving size. Roughage is fibre.
        let nutrients: [Nutrient] = [
            .energy, .totalFat, .saturatedFat, .cholesterol, .sodium, .totalCarbohydrate, .dietaryFiber, .totalSugars, .protein,
        ]
        return sections.flatMap { section in
            section.foods.map { food in
                let grams = Double(food[1])
                let values = zip(nutrients, food.dropFirst(2)).compactMap { nutrient, text in
                    Double(text).map { (nutrient, $0) }
                }
                return RestaurantMenuItem(
                    name: food[0], section: section.title, servingText: "\(food[1]) g", servingGrams: grams,
                    nutrients: Dictionary(uniqueKeysWithValues: values))
            }
        }
    }

    // MARK: - Pages

    /// The page for most links: a table for each section.
    static var menuHTML: String { menuPage(of: sections) }

    /// The page for a link with `specials` in it: a food the menu has, with
    /// the same values, and one it doesn't.
    static var specialsHTML: String {
        menuPage(of: [
            Section(title: "Mains", foods: [["Lane Smash Burger", "290", "680", "38", "15", "120", "1090", "46", "3", "9", "38"]]),
            Section(title: "Specials", foods: [["Smoked Trout Potato Cakes", "240", "430", "22", "5", "70", "870", "36", "4", "4", "21"]]),
        ])
    }

    private static func menuPage(of sections: [Section]) -> String {
        let headings = header.map { "<th>\($0.joined(separator: "<br>"))</th>" }.joined()
        let tables = sections.map { section in
            let rows = section.foods.map { "<tr>" + $0.map { "<td>\($0)</td>" }.joined() + "</tr>" }.joined(separator: "\n")
            return "<h2>\(section.title)</h2>\n<table><thead><tr>\(headings)</tr></thead><tbody>\n\(rows)\n</tbody></table>"
        }
        return page(title: "\(name) | Nutrition", body: "<h1>Nutrition</h1>\n" + tables.joined(separator: "\n"))
    }

    /// The page for a link with `single` in it: one food's nutrient list.
    static var singleFoodHTML: String {
        let values = [
            ("Serving Size", "290 g"), ("Calories", "680"), ("Fat", "38 g"), ("Saturated Fat", "15 g"),
            ("Cholesterol", "120 mg"), ("Sodium", "1090 mg"), ("Carbohydrate", "46 g"), ("Fibre", "3 g"),
            ("Sugars", "9 g"), ("Protein", "38 g"),
        ]
        let list = values.map { "<dt>\($0)</dt><dd>\($1)</dd>" }.joined(separator: "\n")
        return page(title: "\(name) | Lane Smash Burger", body: "<h1>Lane Smash Burger</h1>\n<dl>\n\(list)\n</dl>")
    }

    /// The page for a link with `no-menu` in it, for the error state.
    static var pageWithoutMenuHTML: String {
        page(title: "\(name) | About Us", body: "<h1>About Us</h1>\n<p>We have cooked on Juniper Lane since 2014.</p>")
    }

    private static func page(title: String, body: String) -> String {
        """
        <!doctype html>
        <html lang="en"><head><meta charset="utf-8"><title>\(title)</title>
        <style>
        body { font-family: Helvetica, sans-serif; margin: 16px; }
        h2 { margin: 20px 0 6px; }
        table { border-collapse: collapse; font-size: 11px; }
        th, td { padding: 2px 6px; text-align: right; }
        th:first-child, td:first-child { text-align: left; }
        dl { display: grid; grid-template-columns: 12em 8em; font-size: 14px; }
        dd { margin: 0; }
        </style></head>
        <body>\(body)</body></html>
        """
    }

    // MARK: - PDF

    /// The same menu as a one-page PDF, for a link that ends in `.pdf`.
    static func menuPDF() -> Data {
        let data = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: 792, height: 612)
        let details = [kCGPDFContextTitle: name] as CFDictionary
        guard let consumer = CGDataConsumer(data: data), let context = CGContext(consumer: consumer, mediaBox: &box, details) else {
            return Data()
        }
        let ink = CGColor(gray: 0, alpha: 1)
        func draw(_ text: String, size: CGFloat = 7, bold: Bool = false, column: Int = 0, baseline: CGFloat) {
            let x: CGFloat = column == 0 ? 36 : 136 + CGFloat(column) * 58
            LabelScanService.drawText(text, size: size, bold: bold, color: ink, leftAt: x, baseline: baseline, in: context)
        }

        context.beginPDFPage(nil)
        draw(name, size: 16, bold: true, baseline: 560)
        for (column, lines) in header.enumerated() {
            for (index, line) in lines.reversed().enumerated() {
                draw(line, column: column, baseline: 510 + CGFloat(index) * 10)
            }
        }
        var baseline: CGFloat = 510
        for section in sections {
            baseline -= 24
            draw(section.title, size: 10, bold: true, baseline: baseline)
            for food in section.foods {
                baseline -= 16
                for (column, text) in food.enumerated() { draw(text, column: column, baseline: baseline) }
            }
        }
        context.endPDFPage()
        context.closePDF()
        return data as Data
    }
}
