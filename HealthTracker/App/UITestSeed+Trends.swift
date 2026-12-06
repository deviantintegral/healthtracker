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
