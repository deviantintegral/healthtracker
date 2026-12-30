import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// Today: the calorie summary, then today's meals with the Log's editing,
/// then the day's nutrients. It is the Log's view in its Today mode
/// (`LogView.Mode.today`), so every editing path is the Log's own.
struct TodayView: View {
    let day: LoggedDay
    @Binding var inspectorShown: Bool

    init(day: LoggedDay = .today, inspectorShown: Binding<Bool>) {
        self.day = day
        _inspectorShown = inspectorShown
    }

    var body: some View {
        // File menu and reminder requests open in the Log, never here.
        LogView(mode: .today(day), newItem: .constant(nil), inspectorShown: $inspectorShown)
    }
}

/// Loads a day's `DaySummary`, reloading when its meals, entries, goals or
/// activity change, and hands it to `content`.
struct DaySummaryReader<Content: View>: View {
    let day: LoggedDay
    @ViewBuilder let content: (DaySummary?) -> Content

    @Environment(\.modelContext) private var modelContext
    // Not read directly: they make the view refresh when the day's
    // entries, goals or activity change.
    @Query private var meals: [Meal]
    @Query private var entries: [FoodEntry]
    @Query(CalorieGoal.history) private var goals: [CalorieGoal]
    @Query(NutrientGoal.history) private var nutrientGoals: [NutrientGoal]
    @Query private var activities: [DailyActivity]

    init(day: LoggedDay, @ViewBuilder content: @escaping (DaySummary?) -> Content) {
        self.day = day
        self.content = content
        _meals = Query(Meal.candidates(for: day))
        let since = day.start(in: .current).addingTimeInterval(-DayWindowSlack.seconds)
        _entries = Query(filter: #Predicate<FoodEntry> { $0.createdAt >= since })
        _activities = Query(filter: #Predicate<DailyActivity> { $0.day >= since })
    }

    var body: some View {
        content(summary)
    }

    private var summary: DaySummary? {
        // The meals' entries too: a food moved here from another day keeps
        // its old `createdAt`, so `entries` (a window by `createdAt`) misses it.
        _ = (meals.count, entries.count, goals.count, nutrientGoals.count, activities.count, meals.map { $0.entries?.count ?? 0 })
        return try? DaySummary.load(day: day, in: modelContext)
    }
}

/// Today's calorie summary, above its meals: Calories Remaining (with a bar
/// of the food eaten against the day's budget) and Active Energy in large
/// type, then the Calories section, which reads as a sum: Goal, Food,
/// Active Energy, Remaining. Where
/// the inspector is available its figures and rows select into it;
/// elsewhere the Goal row opens My Goals.
struct TodaySummarySections: View {
    let day: LoggedDay
    @Binding var selection: Set<LogSelection>
    /// Whether rows select into the inspector.
    let selectsRows: Bool
    /// Opens My Goals in Settings, where the goal is set.
    let openSettings: () -> Void

    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    var body: some View {
        DaySummaryReader(day: day) { summary in
            // The most important figures first, with no header: side by
            // side, or stacked when that doesn't fit (large text, narrow
            // windows).
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    figures(summary)
                    #if os(iOS)
                    // A row of its own under the figures: in Active
                    // Energy's half-width column its title wrapped.
                    if summary?.activeKilocalories == nil {
                        ConnectHealthPrompt()
                    }
                    #endif
                }
                .padding(.vertical, 4)
            }

            DayCaloriesSection(
                summary: summary,
                energyUnit: energyUnit,
                foodIdentifier: "today-food",
                rowIdentifierPrefix: "today",
                setGoal: AnyView(setGoalButton),
                // Where rows select, the inspector's Change Goal (and, on
                // the Mac, double-click) opens My Goals instead.
                editGoal: selectsRows ? nil : openSettings,
                tag: LogSelection.summary
            )
        }
    }

    /// Calories Remaining and Active Energy: side by side, or stacked when
    /// that doesn't fit (large text, narrow windows).
    private func figures(_ summary: DaySummary?) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 24) {
                selectable(remainingFigure(summary), as: .remaining, identifier: "today-remaining-figure")
                    .frame(maxWidth: .infinity, alignment: .leading)
                selectable(activeEnergyFigure(summary), as: .activeEnergy, identifier: "today-active-energy-figure")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: 16) {
                selectable(remainingFigure(summary), as: .remaining, identifier: "today-remaining-figure")
                selectable(activeEnergyFigure(summary), as: .activeEnergy, identifier: "today-active-energy-figure")
            }
        }
        // On the figures as a whole: `ViewThatFits` builds both layouts,
        // and a tip on each copy of a figure could show twice.
        .screenTip(TodayTip.init)
    }

    private func format(_ kilocalories: Double) -> String {
        energyUnit.format(kilocalories: kilocalories)
    }

    /// Where the inspector is available, a click or tap on the figure
    /// selects it, with a tinted background while selected. The figure
    /// shares a list row with the other, so the row itself has no tag. Its
    /// own buttons (Connect Apple Health) still take their taps.
    @ViewBuilder
    private func selectable(_ figure: some View, as row: TodayRow, identifier: String) -> some View {
        if selectsRows {
            figure
                .padding(8)
                .background(selection == [.summary(row)] ? Color.accentColor.opacity(0.15) : .clear, in: .rect(cornerRadius: 8))
                .contentShape(.rect)
                .onTapGesture { selection = [.summary(row)] }
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isButton)
                // VoiceOver can't reach the tap gesture.
                .accessibilityAction(named: "Show Details") { selection = [.summary(row)] }
                .accessibilityIdentifier(identifier)
        } else {
            figure
        }
    }

    /// Calories Remaining or Over, with the calorie bar under it when
    /// there's a goal. Both of `ViewThatFits`'s layouts build it, so both
    /// show the bar.
    private func remainingFigure(_ summary: DaySummary?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            remainingValue(summary)
            if let summary {
                calorieBar(summary)
            }
        }
    }

    /// Food eaten as a share of the day's budget (the goal plus Active
    /// Energy), from HealthCore's `CalorieBudget`: full once over, in one
    /// colour in every state, so Calories Over stays neutral. Hidden
    /// without a goal.
    @ViewBuilder
    private func calorieBar(_ summary: DaySummary) -> some View {
        let budget = CalorieBudget(goal: summary.goalKilocalories, eaten: summary.eatenKilocalories, active: summary.activeKilocalories)
        if let share = budget.eatenShare, let total = budget.budgetKilocalories {
            ShareBar(fraction: share)
                .accessibilityElement()
                .accessibilityLabel(Text("Eaten"))
                .accessibilityValue(Text("\(format(summary.eatenKilocalories)) of \(format(total))"))
                .accessibilityIdentifier("today-calorie-bar")
        }
    }

    /// Calories Remaining, or Calories Over once the day is past its goal.
    /// With no goal, "No goal" takes the number's place; Set a Goal is on
    /// the Goal row.
    @ViewBuilder
    private func remainingValue(_ summary: DaySummary?) -> some View {
        switch summary?.remaining.display ?? .noGoal {
        case .noGoal:
            SummaryFigure(title: String(localized: "Calories Remaining"), value: nil, identifier: "today-remaining", prominence: .primary) {
                Text("No goal")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("today-remaining-no-goal")
            }
        case .remaining(let value):
            SummaryFigure(title: String(localized: "Calories Remaining"), value: format(value), identifier: "today-remaining", prominence: .primary) {
                EmptyView()
            }
        case .over(let value):
            SummaryFigure(title: String(localized: "Calories Over"), value: format(value), identifier: "today-remaining", prominence: .primary) {
                EmptyView()
            }
        }
    }

    /// Active Energy, or a note that there's none (Connect Apple Health is
    /// in its own row under the figures).
    private func activeEnergyFigure(_ summary: DaySummary?) -> some View {
        SummaryFigure(
            title: String(localized: "Active Energy"),
            value: summary?.activeKilocalories.map(format),
            identifier: "today-active-energy",
            prominence: .secondary
        ) {
            Text("No activity data")
                .foregroundStyle(.secondary)
        }
    }

    /// The Goal row's button without a goal: opens Settings, where the goal
    /// is set, with the gear the Settings toolbar button uses.
    @ViewBuilder
    private var setGoalButton: some View {
        #if os(macOS)
        Button("Set a Goal", systemImage: "gearshape", action: openSettings)
            .accessibilityIdentifier("today-set-goal")
        #else
        // Borderless, so a tap presses only this button, not the Goal row
        // it sits in.
        Button("Set a Goal", systemImage: "gearshape", action: openSettings)
            .buttonStyle(.borderless)
            .accessibilityIdentifier("today-set-goal")
        #endif
    }
}

/// Today's nutrient totals, below its meals.
struct TodayNutrientsSection: View {
    let day: LoggedDay

    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    var body: some View {
        DaySummaryReader(day: day) { summary in
            DayNutrientsSection(
                summary: summary,
                energyUnit: energyUnit,
                nothingLogged: "Nothing logged today.",
                incompleteFooter: "≥ means some of today’s foods don’t list that nutrient, so the total is at least this much.",
                rowIdentifierPrefix: "today",
                tag: LogSelection.summary
            )
        }
    }
}

/// The inspector for a selected Today figure or summary row.
struct TodaySummaryInspector: View {
    let day: LoggedDay
    let row: TodayRow
    let openSettings: () -> Void

    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    var body: some View {
        DaySummaryReader(day: day) { summary in
            TodayInspector(selection: row, summary: summary, energyUnit: energyUnit, openSettings: openSettings)
        }
    }
}

/// One of the summary's large figures: a caption above a number, read by
/// VoiceOver as one element (caption, then value). Without a value the
/// caption stays and `fallback` takes the number's place.
private struct SummaryFigure<Fallback: View>: View {
    enum Prominence {
        /// Calories Remaining: the largest figure on Today.
        case primary
        case secondary
    }

    let title: String
    let value: String?
    let identifier: String
    let prominence: Prominence
    @ViewBuilder let fallback: Fallback

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .accessibilityHidden(value != nil)
            if let value {
                // The value keeps the identifier, so UI tests read "1,850
                // kcal" from it; VoiceOver reads the caption as its label.
                Text(value)
                    .font(prominence == .primary ? .largeTitle : .title)
                    .fontWeight(.bold)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .accessibilityLabel(title)
                    .accessibilityValue(value)
                    .accessibilityIdentifier(identifier)
            } else {
                fallback
            }
        }
    }
}

#if os(iOS)
/// Offers to connect Apple Health when Today has no Active Energy, or when
/// Weight has no weights. Shows nothing once connected, or on a device
/// without Health.
struct ConnectHealthPrompt: View {
    var identifier = "today-connect-health"

    /// Optional, so previews without a coordinator don't crash.
    @Environment(HealthSyncCoordinator.self) private var healthSync: HealthSyncCoordinator?

    var body: some View {
        if let healthSync, healthSync.isAvailable, !healthSync.isConnected {
            Button("Connect Apple Health", systemImage: "heart") {
                Task { await healthSync.connect() }
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier(identifier)
        }
    }
}
#endif

/// Matches HealthStore's day window: a day's records fall within 14 hours
/// either side of its UTC bounds.
enum DayWindowSlack {
    static let seconds: TimeInterval = 14 * 3600
}
