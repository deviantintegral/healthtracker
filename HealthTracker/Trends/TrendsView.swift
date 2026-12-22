import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// Weight, calories and macros over a range ending today. Every number
/// comes from HealthCore's `TrendReport`; these views only draw it.
struct TrendsView: View {
    let today: LoggedDay
    @Binding var newItem: NewItem?
    /// The window's Show/Hide Inspector choice.
    @Binding var inspectorShown: Bool

    /// Per window, so two Mac windows can show different ranges and each
    /// window restores its own.
    @SceneStorage("trendRange") private var range: TrendRange = .month
    @Environment(\.inspectorAvailable) private var inspectorAvailable

    /// The day or week clicked in any chart, shown in the inspector; `nil`
    /// shows the latest. Cleared when the range changes.
    @State private var inspected: TrendBucket?
    /// The content's report, for the inspector. Kept here, outside the
    /// content rebuilt for each range, so the inspector column isn't
    /// rebuilt with it.
    @State private var loaded: TrendsLoad = .loading

    var body: some View {
        TrendsContent(
            range: $range,
            today: today,
            newItem: $newItem,
            inspected: $inspected,
            published: $loaded,
            inspecting: inspecting
        )
        // The queries are windowed on the range and day.
        .id(TrendsContent.Key(range: range, today: today))
        .navigationTitle(AppSection.trends.title)
        .focusedSceneValue(\.trendRange, $range)
        .sectionInspector(isPresented: $inspectorShown) { inspector }
        // Stored bindings and an Equatable value only (see
        // `SectionInspectorModifier.shown`).
        .focusedSceneValue(\.trendInspected, steps == nil ? nil : $inspected)
        .focusedSceneValue(\.trendSteps, steps)
        .onChange(of: range) { inspected = nil }
    }

    /// Whether clicks select a bucket for the inspector: only while it's
    /// shown, so iPhone and compact iPad keep their in-card readouts alone.
    private var inspecting: Bool { inspectorAvailable && inspectorShown }

    /// The report for this range and day, once loaded.
    private var report: TrendReport? {
        guard case .loaded(let report, _) = loaded, report.range == range, report.today == today else { return nil }
        return report
    }

    /// The weight goal's progress for the inspector; `nil` without a goal.
    private var goalSummary: WeightGoalSummary? {
        guard report != nil, case .loaded(_, let summary) = loaded else { return nil }
        return summary
    }

    @ViewBuilder
    private var inspector: some View {
        if let report {
            TrendsInspector(report: report, goalSummary: goalSummary, inspected: $inspected)
        } else if case .failed = loaded {
            InspectorEmptyState()
        } else {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var steps: TrendSteps? {
        guard inspecting, let report, let bucket = report.inspectedBucket(inspected) else { return nil }
        return TrendSteps(report: report, inspected: bucket)
    }
}

/// A Trends report as it loads.
private enum TrendsLoad {
    case loading
    /// The report, and the weight goal's progress for the weight card and inspector.
    case loaded(TrendReport, WeightGoalSummary?)
    case failed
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
    /// The bucket clicked for the inspector (see `TrendsView`).
    @Binding var inspected: TrendBucket?
    /// Where the report goes for the inspector.
    @Binding var published: TrendsLoad
    /// Whether the inspector is shown, so clicks select for it.
    let inspecting: Bool
    let today: LoggedDay

    /// The cached report. Rebuilt when `changeToken` changes.
    @State private var loaded: TrendsLoad = .loading

    // Not drawn directly: they make the view rebuild the report when the
    // range's records, any weight or any goal change.
    @Query private var meals: [Meal]
    @Query private var entries: [FoodEntry]
    @Query private var activities: [DailyActivity]
    @Query private var weights: [WeightEntry]
    @Query private var goals: [CalorieGoal]
    @Query private var weightGoals: [WeightGoal]
    @Query private var profiles: [UserProfile]
    /// The first meal ever logged. The queries above start at the range, so
    /// they miss a meal logged before it, which moves the charts' start.
    /// (The loader skips empty meals, which sync can leave; this doesn't,
    /// so behind one of those a new first meal waits for the next reload.)
    @Query private var earliestMeals: [Meal]

    init(
        range: Binding<TrendRange>,
        today: LoggedDay,
        newItem: Binding<NewItem?>,
        inspected: Binding<TrendBucket?>,
        published: Binding<TrendsLoad>,
        inspecting: Bool
    ) {
        _range = range
        _newItem = newItem
        _inspected = inspected
        _published = published
        self.inspecting = inspecting
        self.today = today
        // All has no fixed start: it observes everything.
        let first = range.wrappedValue.fixedFirstDay(endingOn: today, firstWeekday: Calendar.current.firstWeekday)
        let since = first.map { $0.start(in: .current).addingTimeInterval(-DayWindowSlack.seconds) } ?? .distantPast
        _meals = Query(filter: #Predicate<Meal> { $0.timestamp >= since })
        _entries = Query(filter: #Predicate<FoodEntry> { $0.createdAt >= since })
        _activities = Query(filter: #Predicate<DailyActivity> { $0.day >= since })
        var earliest = FetchDescriptor<Meal>(sortBy: [SortDescriptor(\.timestamp)])
        earliest.fetchLimit = 1
        _earliestMeals = Query(earliest)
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
                .screenTip(TrendsTip.init)
                .accessibilityIdentifier("trends-range")

                switch loaded {
                case .loading:
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 200)
                case .loaded(let report, let goalSummary):
                    let inspection = chartInspection(in: report)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 340), spacing: 16, alignment: .top)], spacing: 16) {
                        WeightCard(report: report, goalSummary: goalSummary, unit: weightUnit, newItem: $newItem, inspection: inspection)
                        switch report.loggedFood {
                        case .drawn:
                            CaloriesCard(report: report, unit: energyUnit, inspection: inspection)
                            MacrosCard(report: report, inspection: inspection)
                        case .onlyToday:
                            OnlyTodayCard(range: $range)
                        case .nothing:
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
        .task(id: reloadKey) {
            if case .loaded = loaded {
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }
            }
            loaded = load()
            published = loaded
        }
    }

    /// The inspected bucket and how a click selects one, while the
    /// inspector is shown.
    private func chartInspection(in report: TrendReport) -> TrendInspection? {
        guard inspecting else { return nil }
        return TrendInspection(bucket: report.inspectedBucket(inspected)) { inspected = $0 }
    }

    private var changeToken: Int {
        TrendLoader.changeToken(meals: meals, entries: entries, activities: activities, weights: weights, goals: goals)
    }

    /// `changeToken`, plus what the token doesn't cover: the weight goal,
    /// the profile (behind the goal's maintenance estimate) and the first
    /// meal ever logged (where the charts start).
    private var reloadKey: Int {
        var hasher = Hasher()
        hasher.combine(changeToken)
        for goal in weightGoals {
            hasher.combine(goal.goalKilograms)
            hasher.combine(goal.startKilograms)
            hasher.combine(goal.targetDay)
            hasher.combine(goal.updatedAt)
        }
        for profile in profiles {
            hasher.combine(profile.persistentModelID)
            hasher.combine(profile.updatedAt)
        }
        hasher.combine(earliestMeals.first?.timestamp)
        return hasher.finalize()
    }

    private func load() -> TrendsLoad {
        do {
            let report = try TrendLoader.report(
                range: range,
                today: today,
                firstWeekday: Calendar.current.firstWeekday,
                in: modelContext
            )
            // The goal's text is optional: a failed read only hides it.
            let summary = try? WeightGoalStatus.load(today: today, in: modelContext).summary
            return .loaded(report, summary)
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

/// Replaces the Calories and Macros cards in the ranges drawn as averages
/// when today is the only day logged: averages leave today out until it's
/// over, and Week draws it.
private struct OnlyTodayCard: View {
    @Binding var range: TrendRange

    var body: some View {
        TrendCard(title: String(localized: "Calories and Macros"), systemImage: "fork.knife") {
            ContentUnavailableView {
                Label("Only Today Is Logged", systemImage: "fork.knife")
            } description: {
                Text("This range shows averages of finished days, so today counts from tomorrow. See today’s calories and macros in Week.")
            } actions: {
                Button("Show Week") { range = .week }
                    .accessibilityIdentifier("trends-show-week")
            }
            .accessibilityIdentifier("trends-only-today")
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
        case .all: String(localized: "All")
        }
    }

    /// "in the past week", for empty states and accessibility summaries.
    var periodPhrase: String {
        switch self {
        case .week: String(localized: "in the past week")
        case .month: String(localized: "in the past 30 days")
        case .sixMonths: String(localized: "in the past 6 months")
        case .year: String(localized: "in the past year")
        case .all: String(localized: "since you started")
        }
    }
}

extension TrendGranularity {
    /// The calendar unit one bucket spans, for chart x-values.
    var bucketUnit: Calendar.Component {
        switch self {
        case .day: .day
        case .week: .weekOfYear
        case .month: .month
        }
    }
}
