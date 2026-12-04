import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// Today's calories and nutrients.
struct TodayView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    // These queries aren't read directly: they make the view refresh when
    // today's meals, entries, goals or activity change.
    @Query private var meals: [Meal]
    @Query private var entries: [FoodEntry]
    @Query(CalorieGoal.history) private var goals: [CalorieGoal]
    @Query private var activities: [DailyActivity]
    #if os(iOS)
    @State private var settingsShown = false
    #endif

    private let day: LoggedDay

    init(day: LoggedDay = .today) {
        self.day = day
        _meals = Query(Meal.candidates(for: day))
        let since = day.start(in: .current).addingTimeInterval(-DayWindowSlack.seconds)
        _entries = Query(filter: #Predicate<FoodEntry> { $0.createdAt >= since })
        _activities = Query(filter: #Predicate<DailyActivity> { $0.day >= since })
    }

    var body: some View {
        let summary = refreshedSummary
        List {
            Section("Calories") {
                LabeledContent("Goal", value: summary?.goalKilocalories.map(format) ?? String(localized: "No goal set"))
                LabeledContent("Food") {
                    Text(format(summary?.eatenKilocalories ?? 0))
                        .accessibilityIdentifier("today-food")
                }
                LabeledContent("Active Energy", value: summary?.activeKilocalories.map(format) ?? String(localized: "No activity data"))
                #if os(iOS)
                if summary?.activeKilocalories == nil {
                    ConnectHealthPrompt()
                }
                #endif
                LabeledContent {
                    if case .kilocalories(let value) = summary?.remaining {
                        Text(format(value))
                            .font(.headline)
                            .accessibilityIdentifier("today-remaining")
                    } else {
                        setGoalButton
                    }
                } label: {
                    Text("Remaining").font(.headline)
                }
            }

            Section {
                if let summary, !summary.nutrition.totals.isEmpty {
                    ForEach(summary.nutrition.totals.knownNutrients) { nutrient in
                        NutrientTotalRow(
                            nutrient: nutrient,
                            amount: summary.nutrition.totals[nutrient] ?? 0,
                            incomplete: summary.nutrition.incomplete.contains(nutrient),
                            energyUnit: energyUnit
                        )
                    }
                } else {
                    Text("Nothing logged today.")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Nutrients")
            } footer: {
                if let summary, !summary.nutrition.incomplete.isEmpty {
                    Text("≥ means some of today's foods don't list that nutrient, so the total is at least this much.")
                }
            }
        }
        .navigationTitle(AppSection.today.title)
    }

    private var refreshedSummary: DaySummary? {
        _ = (meals.count, entries.count, goals.count, activities.count)
        return try? DaySummary.load(day: day, in: modelContext)
    }

    private func format(_ kilocalories: Double) -> String {
        energyUnit.format(kilocalories: kilocalories)
    }

    /// Opens Settings, where the goal is set, with the gear the Settings
    /// toolbar button uses.
    @ViewBuilder
    private var setGoalButton: some View {
        #if os(macOS)
        SettingsLink { Label("Set a Goal", systemImage: "gearshape") }
            .accessibilityIdentifier("today-set-goal")
        #else
        Button("Set a Goal", systemImage: "gearshape") { settingsShown = true }
            .accessibilityIdentifier("today-set-goal")
            .sheet(isPresented: $settingsShown) {
                SettingsView()
                    .preferredColorScheme(UITestSeed.colorScheme)
            }
        #endif
    }
}

#if os(iOS)
/// Offers to connect Apple Health when Today has no Active Energy. Shows
/// nothing once connected, or on a device without Health.
private struct ConnectHealthPrompt: View {
    /// Optional, so previews without a coordinator don't crash.
    @Environment(HealthSyncCoordinator.self) private var healthSync: HealthSyncCoordinator?

    var body: some View {
        if let healthSync, healthSync.isAvailable, !healthSync.isConnected {
            Button("Connect Apple Health", systemImage: "heart") {
                Task { await healthSync.connect() }
            }
            .accessibilityIdentifier("today-connect-health")
        }
    }
}
#endif

private struct NutrientTotalRow: View {
    let nutrient: Nutrient
    let amount: Double
    let incomplete: Bool
    let energyUnit: EnergyUnit

    var body: some View {
        LabeledContent {
            Text((incomplete ? "≥ " : "") + value)
        } label: {
            Text(nutrient.name)
                .padding(.leading, CGFloat(nutrient.labelIndent) * 12)
        }
    }

    private var value: String {
        if nutrient == .energy {
            return energyUnit.format(kilocalories: amount)
        }
        return nutrient.format(amount)
    }
}

/// Matches HealthStore's day window: a day's records fall within 14 hours
/// either side of its UTC bounds.
enum DayWindowSlack {
    static let seconds: TimeInterval = 14 * 3600
}
