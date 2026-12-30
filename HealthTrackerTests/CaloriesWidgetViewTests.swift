import Foundation
import HealthCore
import ImageIO
import SwiftUI
import Testing
import UniformTypeIdentifiers
import WidgetKit

/// Draws the Calories widget (compiled into this target, as an extension's
/// code can't be imported) in each family and state, and attaches the images
/// for the pull request. The strings and rules are HealthCore's
/// `WidgetCaloriesTests`. The system's own background, tinting and redaction
/// aren't drawn here.
@MainActor
struct CaloriesWidgetViewTests {
    private static let zone = TimeZone(identifier: "America/Toronto")!
    /// 10:12 in Toronto on 10 March 2026.
    private static let now = Date(timeIntervalSince1970: 1_773_151_920)
    private static let today = LoggedDay(date: now, timeZone: zone)

    private struct Case {
        let name: String
        let calories: WidgetCalories
        var redaction: RedactionReasons = []
    }

    private static func snapshot(
        eaten: Double, goal: Double?, entries: [NutrientValues], day: LoggedDay = today, unit: EnergyUnit = .kilocalories
    ) -> WidgetSnapshot {
        WidgetSnapshot(
            day: day, eatenKilocalories: eaten, goalKilocalories: goal,
            remaining: .compute(goal: goal, eaten: eaten, active: nil),
            nutrition: DailyNutrition.total(of: entries), hasEntries: !entries.isEmpty,
            energyUnit: unit, createdAt: now
        )
    }

    private static func calories(_ snapshot: WidgetSnapshot?) -> WidgetCalories {
        WidgetCalories(snapshot: snapshot, now: now, timeZone: zone)
    }

    private static let cases: [Case] = {
        let lunch = NutrientValues([.protein: 62.4, .totalCarbohydrate: 134.2, .totalFat: 41])
        // A quick entry that lists fat only, so protein is a lower bound.
        let partial = [NutrientValues([.protein: 62.4, .totalFat: 41]), NutrientValues([.totalFat: 12.5])]
        let left = calories(snapshot(eaten: 1180, goal: 2000, entries: [lunch]))
        return [
            Case(name: "left", calories: left),
            Case(name: "over", calories: calories(snapshot(eaten: 2120, goal: 2000, entries: [lunch]))),
            Case(name: "no-goal", calories: calories(snapshot(eaten: 1850, goal: nil, entries: [lunch]))),
            Case(name: "incomplete-macros", calories: calories(snapshot(eaten: 1180, goal: 2000, entries: partial))),
            Case(name: "large-kj", calories: calories(snapshot(eaten: 2510, goal: 5300, entries: [lunch.scaled(by: 2.7)], unit: .kilojoules))),
            Case(name: "waiting", calories: calories(snapshot(eaten: 1180, goal: 2000, entries: [lunch], day: today.adding(days: -1)))),
            Case(name: "no-data", calories: calories(nil)),
            Case(name: "placeholder", calories: .placeholder),
            Case(name: "hidden", calories: left, redaction: .privacy),
        ]
    }()

    #if os(iOS)
    /// The content sizes of a 6.1-inch iPhone's widgets, inside the margins.
    private static let families: [(name: String, family: WidgetFamily, size: CGSize)] = [
        ("small", .systemSmall, CGSize(width: 126, height: 126)),
        ("medium", .systemMedium, CGSize(width: 306, height: 126)),
        ("circular", .accessoryCircular, CGSize(width: 72, height: 72)),
        ("rectangular", .accessoryRectangular, CGSize(width: 160, height: 72)),
        ("inline", .accessoryInline, CGSize(width: 200, height: 24)),
    ]
    #else
    private static let families: [(name: String, family: WidgetFamily, size: CGSize)] = [
        ("small", .systemSmall, CGSize(width: 132, height: 132)),
        ("medium", .systemMedium, CGSize(width: 312, height: 132)),
    ]
    #endif

    @Test func everyFamilyDrawsEveryState() throws {
        for (name, family, size) in Self.families {
            for scheme in [ColorScheme.light, .dark] {
                let sheet = VStack(alignment: .leading, spacing: 12) {
                    ForEach(Self.cases, id: \.name) { item in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: item.name)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            CaloriesWidgetView(calories: item.calories, family: family)
                                .redacted(reason: item.redaction)
                                .frame(width: size.width, height: size.height)
                                .padding(16)
                                .background(scheme == .dark ? Color(white: 0.17) : .white, in: .rect(cornerRadius: 22))
                        }
                    }
                }
                .padding(16)
                .background(scheme == .dark ? Color.black : Color(white: 0.88))
                .environment(\.colorScheme, scheme)

                let renderer = ImageRenderer(content: sheet)
                renderer.scale = 2
                let image = try #require(renderer.cgImage, "\(name) didn’t render")
                #expect(image.width > Int(size.width))
                let png = try Self.png(image)
                Attachment.record(png, named: "widget-\(name)-\(scheme == .dark ? "dark" : "light").png")
            }
        }
    }

    private static func png(_ image: CGImage) throws -> Data {
        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }
}
