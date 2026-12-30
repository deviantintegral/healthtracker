import HealthCore
import HealthStore
import SwiftData
import SwiftUI

extension FocusedValues {
    /// The bucket the focused window's Trends inspector shows (`nil` for
    /// the latest), while the inspector is shown. With `trendSteps`, it
    /// lets Previous Day, Next Day and Go to Today step the inspector.
    @Entry var trendInspected: Binding<TrendBucket?>?
    /// Where Previous and Next go from the inspected bucket.
    @Entry var trendSteps: TrendSteps?
}

/// The buckets either side of the one the Trends inspector shows.
struct TrendSteps: Equatable {
    let previous: TrendBucket?
    let next: TrendBucket?
    /// Weekly ranges step by week, and All over a long history by month.
    let granularity: TrendGranularity

    init(report: TrendReport, inspected: TrendBucket) {
        previous = report.bucket(before: inspected)
        next = report.bucket(after: inspected)
        granularity = report.granularity
    }

    var previousTitle: LocalizedStringKey {
        switch granularity {
        case .day: "Previous Day"
        case .week: "Previous Week"
        case .month: "Previous Month"
        }
    }

    var nextTitle: LocalizedStringKey {
        switch granularity {
        case .day: "Next Day"
        case .week: "Next Week"
        case .month: "Next Month"
        }
    }
}

/// The Trends inspector: the clicked day's calories, nutrients and weight,
/// or the clicked week's or month's averages, with Previous and Next to step through
/// the range. With nothing clicked it shows the latest day or week.
struct TrendsInspector: View {
    let report: TrendReport
    /// The weight goal's progress as of today; `nil` without a goal.
    var goalSummary: WeightGoalSummary?
    /// The clicked bucket, shared with the charts; `nil` for the latest.
    @Binding var inspected: TrendBucket?

    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @AppStorage(PreferenceKey.bodyWeightUnit) private var weightUnit: BodyWeightUnit = .localeDefault

    var body: some View {
        if let bucket = report.inspectedBucket(inspected) {
            InspectorPane(title: title(bucket), summary: summary(bucket)) {
                stepButtons(TrendSteps(report: report, inspected: bucket))
                if bucket.isSingleDay {
                    TrendDayDetails(day: bucket.start, energyUnit: energyUnit)
                        // Its queries are windowed on the day.
                        .id(bucket.start)
                } else {
                    weekDetails(bucket)
                }
                weight(bucket)
            }
        } else {
            InspectorEmptyState()
        }
    }

    /// "Tuesday, November 12" for a day, "Week of Nov 12" or "November
    /// 2026" as the cards title a week or month.
    private func title(_ bucket: TrendBucket) -> String {
        guard bucket.isSingleDay else { return bucket.title }
        return bucket.start.chartDate.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }

    private func summary(_ bucket: TrendBucket) -> String? {
        if bucket.isSingleDay {
            return bucket.start == report.today ? String(localized: "Today") : nil
        }
        // A week or month leaves today out until it's over, as the charts do.
        return bucket.contains(report.today)
            ? String(localized: "Daily averages, not counting today")
            : String(localized: "Daily averages")
    }

    private func stepButtons(_ steps: TrendSteps) -> some View {
        Section {
            HStack {
                Button {
                    inspected = steps.previous
                } label: {
                    Label(steps.previousTitle, systemImage: "chevron.backward")
                        .minimumHitTarget()
                }
                .disabled(steps.previous == nil)
                .help(steps.previousTitle)
                .accessibilityIdentifier("trends-inspector-previous")
                Spacer()
                Button {
                    inspected = steps.next
                } label: {
                    Label(steps.nextTitle, systemImage: "chevron.forward")
                        .minimumHitTarget()
                }
                .disabled(steps.next == nil)
                .help(steps.nextTitle)
                .accessibilityIdentifier("trends-inspector-next")
            }
            .labelStyle(.iconOnly)
            // Each button presses alone, not the whole row.
            .buttonStyle(.borderless)
        }
    }

    /// A week's or month's averages, as the charts draw them.
    @ViewBuilder
    private func weekDetails(_ bucket: TrendBucket) -> some View {
        let calories = report.calories.point(containing: bucket.start)
        Section("Calories") {
            LabeledContent("Eaten") {
                Text(calories?.eatenKilocalories.map(energyUnit.format(kilocalories:)) ?? String(localized: "Nothing logged"))
                    .accessibilityIdentifier("trends-inspector-eaten")
            }
            if let budget = calories?.budgetKilocalories {
                LabeledContent("Budget", value: energyUnit.format(kilocalories: budget))
            }
            if let goal = calories?.goalKilocalories {
                LabeledContent("Daily Goal", value: energyUnit.format(kilocalories: goal))
            }
        }
        if let macros = report.macros.point(containing: bucket.start), macros.isLogged {
            Section {
                ForEach(Macro.allCases) { macro in
                    LabeledContent(macro.title) {
                        Text((macros.incomplete.contains(macro) ? "≥ " : "") + macro.nutrient.format(macros.grams[macro] ?? 0))
                    }
                }
            } header: {
                Text("Macros")
            } footer: {
                if !macros.incomplete.isEmpty {
                    if bucket.granularity == .month {
                        Text("≥ means some of the month’s foods don’t list that macro, so the average is at least this much.")
                    } else {
                        Text("≥ means some of the week’s foods don’t list that macro, so the average is at least this much.")
                    }
                }
            }
        }
    }

    /// The day's weigh-ins or the week's or month's average, and the trend at its end.
    private func weight(_ bucket: TrendBucket) -> some View {
        let values = report.weight.selection(for: bucket)
        return Section(AppSection.weight.title) {
            LabeledContent(weighInsLabel(bucket, count: values.weighIns.count)) {
                Text(values.weighIns.isEmpty
                     ? String(localized: "None")
                     : values.weighIns.map(weightUnit.format(kilograms:)).formatted(.list(type: .and, width: .narrow)))
                    .accessibilityIdentifier("trends-inspector-weight")
            }
            if let trend = values.trendKilograms {
                LabeledContent("Trend", value: weightUnit.format(kilograms: trend))
            }
            if let goalSummary {
                WeightGoalHeader(summary: goalSummary, unit: weightUnit, identifier: "trends.inspectorWeightGoal")
            }
        }
    }

    private func weighInsLabel(_ bucket: TrendBucket, count: Int) -> String {
        if !bucket.isSingleDay { return String(localized: "Average") }
        return count > 1 ? String(localized: "Weigh-ins") : String(localized: "Weigh-in")
    }
}

/// A day's Calories and Nutrients, as Today shows them. Its queries make it
/// reload when that day's entries, goals or activity change.
private struct TrendDayDetails: View {
    let day: LoggedDay
    let energyUnit: EnergyUnit

    @Environment(\.modelContext) private var modelContext
    @Query private var meals: [Meal]
    @Query private var entries: [FoodEntry]
    @Query(CalorieGoal.history) private var goals: [CalorieGoal]
    @Query(NutrientGoal.history) private var nutrientGoals: [NutrientGoal]
    @Query private var activities: [DailyActivity]

    init(day: LoggedDay, energyUnit: EnergyUnit) {
        self.day = day
        self.energyUnit = energyUnit
        _meals = Query(Meal.candidates(for: day))
        let since = day.start(in: .current).addingTimeInterval(-DayWindowSlack.seconds)
        _entries = Query(filter: #Predicate<FoodEntry> { $0.createdAt >= since })
        _activities = Query(filter: #Predicate<DailyActivity> { $0.day >= since })
    }

    var body: some View {
        DaySummarySections(
            summary: summary,
            energyUnit: energyUnit,
            nothingLogged: "Nothing logged on this day.",
            incompleteFooter: "≥ means some of this day’s foods don’t list that nutrient, so the total is at least this much.",
            foodIdentifier: "trends-inspector-food"
        )
    }

    private var summary: DaySummary? {
        // The meals' entries too: a food moved here from another day keeps
        // its old `createdAt`, so `entries` (a window by `createdAt`) misses it.
        _ = (meals.count, entries.count, goals.count, nutrientGoals.count, activities.count, meals.map { $0.entries?.count ?? 0 })
        return try? DaySummary.load(day: day, in: modelContext)
    }
}
