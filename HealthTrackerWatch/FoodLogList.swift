import HealthCore
import SwiftUI

/// The iPhone's favourite and recent foods. One tap logs the food again,
/// with the amount shown, into the current meal.
struct FoodLogList: View {
    @Environment(WatchSession.self) private var session

    var body: some View {
        Group {
            if let snapshot = session.snapshot {
                if snapshot.foods.isEmpty {
                    ContentUnavailableView {
                        Label("Log a food on your iPhone first", systemImage: "fork.knife")
                    }
                } else {
                    List(snapshot.foods) { food in
                        row(food)
                    }
                }
            } else {
                OpenOnIPhoneView()
            }
        }
        .navigationTitle("Log")
    }

    private func row(_ food: WatchSnapshot.Food) -> some View {
        let state = session.states[food.id]
        return Button {
            session.log(food)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(food.name)
                        .font(.headline)
                    if food.isFavorite {
                        Spacer(minLength: 4)
                        Image(systemName: "star.fill")
                            .foregroundStyle(.yellow)
                            .accessibilityLabel("Favourite")
                    }
                }
                Text([food.brand, food.amountText].compactMap(\.self).joined(separator: " · "))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                LogStateLabel(state: state)
                    .font(.footnote)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .disabled(state == .sending)
        .accessibilityHint("Logs \(food.amountText) to the current meal")
        .accessibilityIdentifier("watch-food-\(food.name)")
    }
}
