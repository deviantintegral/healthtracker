import SwiftUI

/// Something that was deleted (in another window, or by iCloud) while its
/// editor was open. The editor's Save finds that out with
/// `ModelContext.liveModel(of:)` before it reads or writes the model, and
/// says so instead of closing: what was typed stays, to read or copy, until
/// Cancel.
enum DeletedItem {
    case food
    case recipe
    case loggedFood
    case meal
    case weight
    case restaurant

    var title: String {
        switch self {
        case .food: String(localized: "This Food Was Deleted")
        case .recipe: String(localized: "This Recipe Was Deleted")
        case .loggedFood: String(localized: "This Food Was Deleted from the Log")
        case .meal: String(localized: "This Meal Was Deleted")
        case .weight: String(localized: "This Weight Was Deleted")
        case .restaurant: String(localized: "This Restaurant Was Deleted")
        }
    }

    static var message: String {
        String(localized: "Your changes can’t be saved. Copy anything you want to keep, then choose Cancel.")
    }
}

extension View {
    /// The alert an editor's Save shows when `item` is gone. It only
    /// informs: the editor stays open behind it.
    func deletedItemAlert(_ item: DeletedItem, isPresented: Binding<Bool>) -> some View {
        alert(item.title, isPresented: isPresented) {
            Button("OK") {}
        } message: {
            // A restaurant's name was typed in an alert, which has closed.
            Text(item == .restaurant ? String(localized: "Your changes can’t be saved.") : DeletedItem.message)
        }
        // Save is a toolbar button; see `observes(_:)`.
        .observes(isPresented.wrappedValue)
    }
}
