import Foundation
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

    @MainActor
    static func seedTrendsIfRequested(_ container: ModelContainer, arguments: [String] = ProcessInfo.processInfo.arguments) {
        guard arguments.contains(AppStore.uiTestingArgument), arguments.contains(seedTrendsArgument) else { return }
        do {
            try DemoData.seed(into: container.mainContext)
        } catch {
            fatalError("Could not seed UI test data: \(error)")
        }
    }
}
