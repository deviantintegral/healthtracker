import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// Weight, calories and macros over a range ending today. Every number
/// comes from HealthCore's `TrendReport`; these views only draw it.
struct TrendsView: View {
    let today: LoggedDay
    @Binding var newItem: NewItem?

    /// Per window, so two Mac windows can show different ranges and each
    /// window restores its own.
    @SceneStorage("trendRange") private var range: TrendRange = .month

    var body: some View {
        TrendsContent(range: $range, today: today, newItem: $newItem)
            // The queries are windowed on the range and day.
            .id(TrendsContent.Key(range: range, today: today))
            .navigationTitle(AppSection.trends.title)
            .focusedSceneValue(\.trendRange, $range)
    }
}

private struct TrendsContent: View {
    struct Key: Hashable {
        let range: TrendRange
        let today: LoggedDay
    }

    @Environment(\.modelContext) private var modelContext
    @AppStorage(PreferenceKey.bodyWeightUnit) private var weightUnit: BodyWeightUnit = .localeDefault
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @Binding var range: TrendRange
    @Binding var newItem: NewItem?
    let today: LoggedDay

    /// The cached report. Rebuilt when `changeToken` changes.
    @State private var loaded: Loaded = .loading

    // Not drawn directly: they make the view rebuild the report when the
    // range's records, any weight or any goal change.
    @Query private var meals: [Meal]
    @Query private var entries: [FoodEntry]
    @Query private var activities: [DailyActivity]
    @Query private var weights: [WeightEntry]
    @Query private var goals: [CalorieGoal]

    init(range: Binding<TrendRange>, today: LoggedDay, newItem: Binding<NewItem?>) {
        _range = range
        _newItem = newItem
        self.today = today
        let first = range.wrappedValue.days(endingOn: today, firstWeekday: Calendar.current.firstWeekday).first ?? today
        let since = first.start(in: .current).addingTimeInterval(-DayWindowSlack.seconds)
        _meals = Query(filter: #Predicate<Meal> { $0.timestamp >= since })
        _entries = Query(filter: #Predicate<FoodEntry> { $0.createdAt >= since })
        _activities = Query(filter: #Predicate<DailyActivity> { $0.day >= since })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Picker("Range", selection: $range) {
                    ForEach(TrendRange.allCases) { range in
                        Text(range.title).tag(range)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .accessibilityIdentifier("trends-range")

                switch loaded {
                case .loading:
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 200)
                case .loaded(let report):
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 340), spacing: 16, alignment: .top)], spacing: 16) {
                        WeightCard(report: report, unit: weightUnit, newItem: $newItem)
                        if report.hasLoggedDays {
                            CaloriesCard(report: report, unit: energyUnit)
                            MacrosCard(report: report)
                        } else {
                            NoMealsCard(range: report.range, newItem: $newItem)
                        }
                    }
                case .failed:
                    ContentUnavailableView(
                        "Couldn’t Load Trends",
                        systemImage: "exclamationmark.triangle",
                        description: Text("Your data couldn’t be read. Try again after restarting HealthTracker.")
                    )
                }
            }
            .padding()
        }
        // Rebuild the report only when what it reads changes, not on every
        // body pass. A burst of changes (a Health import or an iCloud
        // catch-up saving in batches) cancels the pending rebuild, so it
        // runs once the burst settles.
        .task(id: changeToken) {
            if case .loaded = loaded {
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }
            }
            loaded = load()
        }
    }

    private enum Loaded {
        case loading
        case loaded(TrendReport)
        case failed
    }

    private var changeToken: Int {
        TrendLoader.changeToken(meals: meals, entries: entries, activities: activities, weights: weights, goals: goals)
    }

    private func load() -> Loaded {
        do {
            return .loaded(try TrendLoader.report(
                range: range,
                today: today,
                firstWeekday: Calendar.current.firstWeekday,
                in: modelContext
            ))
        } catch {
            return .failed
        }
    }
}

/// Replaces the Calories and Macros cards when nothing was logged in the
/// range.
private struct NoMealsCard: View {
    let range: TrendRange
    @Binding var newItem: NewItem?

    var body: some View {
        TrendCard(title: String(localized: "Calories and Macros"), systemImage: "fork.knife") {
            ContentUnavailableView {
                Label("No Meals Logged", systemImage: "fork.knife")
            } description: {
                Text("Nothing was logged \(range.periodPhrase). Log what you eat to see calories and macros over time.")
            } actions: {
                Button("Log a Meal") { newItem = .meal }
                    .accessibilityIdentifier("trends-log-meal")
            }
            .accessibilityIdentifier("trends-no-meals")
        }
    }
}

extension TrendRange {
    var title: String {
        switch self {
        case .week: String(localized: "Week")
        case .month: String(localized: "Month")
        case .sixMonths: String(localized: "6 Months")
        case .year: String(localized: "Year")
        }
    }

    /// "in the past week", for empty states and accessibility summaries.
    var periodPhrase: String {
        switch self {
        case .week: String(localized: "in the past week")
        case .month: String(localized: "in the past 30 days")
        case .sixMonths: String(localized: "in the past 6 months")
        case .year: String(localized: "in the past year")
        }
    }

    /// The calendar unit one bucket spans, for chart x-values.
    var bucketUnit: Calendar.Component { isWeekly ? .weekOfYear : .day }
}
