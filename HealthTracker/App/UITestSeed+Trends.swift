import Foundation
import HealthStore
import SwiftData
import SwiftUI

/// The Trends screenshots' sample data (`DemoData`). Like the rest of
/// `UITestSeed`, it is honoured only together with
/// `AppStore.uiTestingArgument`, which also gives an in-memory store, so it
/// can't touch real data.
extension UITestSeed {
    /// `-seed-trends YES`: fills the store with about seven months of
    /// realistic weigh-ins, meals, goals and Active Energy.
    static let seedTrendsArgument = "-seed-trends"

    /// `-seed-health-weight YES`: adds one weight imported from Health
    /// (source "Smart Scale") yesterday at 7:30, with or without
    /// `-seed-trends`.
    static let seedHealthWeightArgument = "-seed-health-weight"

    /// `-seed-long-history YES`: adds a weigh-in every week for the two
    /// years before `-seed-trends`' data starts (as Health imports from
    /// before the app was used do), so All draws months.
    static let seedLongHistoryArgument = "-seed-long-history"

    @MainActor
    static func seedTrendsIfRequested(_ container: ModelContainer, arguments: [String] = ProcessInfo.processInfo.arguments) {
        guard arguments.contains(AppStore.uiTestingArgument) else { return }
        if arguments.contains(seedTrendsArgument) {
            do {
                try DemoData.seed(into: container.mainContext)
            } catch {
                fatalError("Could not seed UI test data: \(error)")
            }
        }
        if arguments.contains(seedLongHistoryArgument) {
            let context = container.mainContext
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: .now)
            // Weeks 31 to 134 before today: 92 kg easing down to the 84 kg
            // the Trends data starts at.
            for week in 31...134 {
                guard let day = calendar.date(byAdding: .day, value: -7 * week, to: today) else { continue }
                let kilograms = 84 + 8 * Double(week - 31) / 103 + 0.4 * sin(Double(week))
                context.insert(WeightEntry(timestamp: day.addingTimeInterval(6.75 * 3600), kilograms: (kilograms * 10).rounded() / 10))
            }
            try? context.save()
        }
        if arguments.contains(seedHealthWeightArgument) {
            let context = container.mainContext
            let calendar = Calendar.current
            let yesterday = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: .now)) ?? .now
            let date = calendar.date(bySettingHour: 7, minute: 30, second: 0, of: yesterday) ?? yesterday
            _ = try? WeightEntry.upsertFromHealth(sampleUUID: UUID(), date: date, kilograms: 72.5, sourceName: "Smart Scale", in: context)
            try? context.save()
        }
    }
}
