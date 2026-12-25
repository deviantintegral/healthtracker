import SwiftUI

/// What the window asks of Foods while the Restaurants screens cover it: a
/// File menu or View menu command, or a file or name from outside the app.
/// A `DynamicProperty`, so the screens update when a binding's value does.
struct RestaurantRequests: DynamicProperty {
    @Binding var newItem: NewItem?
    @Binding var openedRecipe: URL?
    @Binding var openedMenu: URL?
    @Binding var newFoodName: String?
    /// A sheet or question is up on these screens, so they aren't left.
    @Binding var isBusy: Bool
    /// Back to the foods, which present what was asked for.
    let leave: () -> Void
}

extension View {
    /// Answers `requests` from a Restaurants screen. On macOS the foods list
    /// under it doesn't see changes while it's covered, so each screen does.
    ///
    /// - Parameter showList: View > Show Restaurants. `nil` on a screen with
    ///   another over it, which answers instead.
    func answers(_ requests: RestaurantRequests, showList: (() -> Void)?) -> some View {
        modifier(AnswersRestaurantRequests(requests: requests, showList: showList))
    }
}

private struct AnswersRestaurantRequests: ViewModifier {
    let requests: RestaurantRequests
    let showList: (() -> Void)?

    func body(content: Content) -> some View {
        content
            .onChange(of: requests.newItem) { _, item in
                guard let item, item.section == .foods else { return }
                if item == .restaurants {
                    guard let showList else { return }
                    requests.newItem = nil
                    if !requests.isBusy { showList() }
                } else if requests.isBusy {
                    // Leaving would lose what's open.
                    requests.newItem = nil
                } else {
                    requests.leave()
                }
            }
            .onChange(of: requests.openedRecipe) { leaveIfIdle() }
            .onChange(of: requests.openedMenu) { leaveIfIdle() }
            .onChange(of: requests.newFoodName) { leaveIfIdle() }
            // A PDF opened while a sheet or question was up here waited.
            .onChange(of: requests.isBusy) {
                if requests.openedMenu != nil { leaveIfIdle() }
            }
    }

    private func leaveIfIdle() {
        if !requests.isBusy { requests.leave() }
    }
}
