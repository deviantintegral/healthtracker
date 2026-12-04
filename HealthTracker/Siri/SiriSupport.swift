import AppIntents
import Foundation
import HealthCore
import HealthIntents
import Observation
import SwiftData

/// Lists the intents package so its intents, entities and enums are part of
/// the app's App Intents metadata.
struct HealthTrackerIntentsPackage: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] {
        [HealthIntentsPackage.self]
    }
}

/// Requests from Siri that the UI carries out. One for the app: the
/// frontmost window claims each request.
@Observable
@MainActor
final class SiriRequests {
    static let shared = SiriRequests()

    /// Launch argument UI tests use to simulate Siri's "add it" answer
    /// after a food wasn't found: `-siri-new-food "Banana bread"`.
    static let newFoodArgument = "-siri-new-food"

    /// A name to open New Food with, until a window claims it.
    private(set) var pendingNewFoodName: String?

    func requestNewFood(named name: String) {
        pendingNewFoodName = name
    }

    /// Takes the pending name, so only one window shows the form.
    func claimNewFood() -> String? {
        defer { pendingNewFoodName = nil }
        return pendingNewFoodName
    }

    /// Under `-ui-testing`, `-siri-new-food <name>` requests New Food as
    /// Siri would.
    func requestFromLaunchArguments(_ arguments: [String] = ProcessInfo.processInfo.arguments) {
        guard arguments.contains(AppStore.uiTestingArgument),
              let index = arguments.firstIndex(of: Self.newFoodArgument),
              arguments.indices.contains(index + 1)
        else { return }
        requestNewFood(named: arguments[index + 1])
    }
}

/// Connects the intents to the running app: the shared container, the
/// user's units and the New Food route, and keeps the Spotlight index up
/// to date.
enum SiriSetup {
    @MainActor
    static func start(container: ModelContainer) -> SpotlightIndexer {
        HealthIntentsEnvironment.register(HealthIntentsEnvironment(
            container: container,
            units: { spokenUnits },
            openNewFood: { SiriRequests.shared.requestNewFood(named: $0) }
        ))
        let indexer = SpotlightIndexer(container: container, units: { spokenUnits })
        indexer.start()
        SiriRequests.shared.requestFromLaunchArguments()
        return indexer
    }

    /// The display units Siri answers in: the same per-device preferences
    /// as the app's screens.
    static var spokenUnits: SiriAnswers.Units {
        SiriAnswers.Units(
            energy: EnergyUnit.current,
            weight: BodyWeightUnit.current == .pounds ? .pounds : .kilograms,
            locale: .current
        )
    }
}
