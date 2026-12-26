import Foundation
import Observation
import SwiftData

/// Which Restaurants screens a window's Foods has pushed. `RootView` owns
/// it, so a menu command, an opened file or Siri can show or leave them.
///
/// An observable object, not bindings: on macOS a pushed screen, and the
/// list under it, don't see the window's state change through a binding.
@Observable
@MainActor
final class RestaurantNavigation: Identifiable {
    let id = UUID()
    /// The Restaurants list is pushed over the foods.
    var showsList = false
    /// The restaurant whose menu is shown over that list.
    var openRestaurant: PersistentIdentifier?

    /// Shows the list, from the foods or over them.
    func showList() {
        openRestaurant = nil
        showsList = true
    }

    /// Back to the foods, which present what was asked for.
    func leave() {
        openRestaurant = nil
        showsList = false
    }
}
