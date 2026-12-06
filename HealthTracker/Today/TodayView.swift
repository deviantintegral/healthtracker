import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// Today's calories and nutrients, with Add Food for each of today's meals.
struct TodayView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    // `meals` is the Meals section's input. The other queries aren't read
    // directly: they make the view refresh when today's entries, goals or
    // activity change.
    @Query private var meals: [Meal]
    @Query private var entries: [FoodEntry]
    @Query(CalorieGoal.history) private var goals: [CalorieGoal]
    @Query private var activities: [DailyActivity]
    @State private var sheet: TodaySheet?
    @Environment(\.inspectorAvailable) private var usesInspector
    /// The row or figure the inspector explains. Set only where the
    /// inspector is available. A stored `@State` binding, never
    /// `Binding(get:set:)` (#194).
    @State private var selection: TodayRow?
    @Binding var inspectorShown: Bool

    private let day: LoggedDay

    init(day: LoggedDay = .today, inspectorShown: Binding<Bool>) {
        _inspectorShown = inspectorShown
        self.day = day
        _meals = Query(Meal.candidates(for: day))
        let since = day.start(in: .current).addingTimeInterval(-DayWindowSlack.seconds)
        _entries = Query(filter: #Predicate<FoodEntry> { $0.createdAt >= since })
        _activities = Query(filter: #Predicate<DailyActivity> { $0.day >= since })
    }

    var body: some View {
        let summary = refreshedSummary
        list(summary)
            .navigationTitle(AppSection.today.title)
            // Applied before the sheet: see `sectionInspector`.
            .sectionInspector(isPresented: $inspectorShown) {
                TodayInspector(
                    selection: selection,
                    summary: summary,
                    energyUnit: energyUnit,
                    openSettings: openSettings
                )
            }
            // A selection made where the inspector was available would
            // otherwise stay behind the plain list (iPad Split View).
            .onChange(of: usesInspector) { _, available in
                if !available { selection = nil }
            }
            // Today's only sheet: rows ask for theirs through `sheet`,
            // because nested sheet modifiers don't reliably present on macOS.
            .sheet(item: $sheet) { sheet in
                switch sheet {
                case .addFood(let meal):
                    // Into today's latest meal of the type, or a new one saved
                    // with the food: the rule the Log's empty meals use.
                    EntryForm(emptyMeal: meal, undoManager: undoManager)
                #if os(iOS)
                case .settings:
                    SettingsView()
                        .uiTestColorScheme()
                #endif
                }
            }
            // Buttons set `sheet`; see `observes(_:)`.
            .observes(sheet == nil)
    }

    /// Where the inspector is available the rows are selectable; elsewhere
    /// the same rows sit in a plain list, with no selection.
    @ViewBuilder
    private func list(_ summary: DaySummary?) -> some View {
        if usesInspector {
            List(selection: $selection) { rows(summary) }
        } else {
            List { rows(summary) }
        }
    }

    /// Presents Settings, where the goal is set (iOS only).
    private func openSettings() {
        #if os(iOS)
        sheet = .settings
        #endif
    }

    @ViewBuilder
    private func rows(_ summary: DaySummary?) -> some View {
        // The most important figures first, with no header: side by
        // side, or stacked when that doesn't fit (large text, narrow
        // windows).
        Section {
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
            .padding(.vertical, 4)
        }

        Section("Meals") {
            ForEach(MealTypeEnergy.rows(for: todaysMeals)) { row in
                MealTypeRow(row: row, energyUnit: energyUnit) {
                    sheet = .addFood(.slot(row.mealType, on: day))
                }
                .tag(TodayRow.meal(row.mealType))
            }
        }

        Section("Calories") {
            LabeledContent("Goal", value: summary?.goalKilocalories.map(format) ?? String(localized: "No goal set"))
                .tag(TodayRow.goal)
                .accessibilityIdentifier("today-row-goal")
            LabeledContent("Food") {
                Text(format(summary?.eatenKilocalories ?? 0))
                    .accessibilityIdentifier("today-food")
            }
            .tag(TodayRow.food)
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
                    .tag(TodayRow.nutrient(nutrient))
                    .accessibilityIdentifier("today-nutrient-\(nutrient.rawValue)")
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
                    // Wraps, rather than truncating beside the inspector
                    // on the Mac.
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var refreshedSummary: DaySummary? {
        _ = (meals.count, entries.count, goals.count, activities.count)
        return try? DaySummary.load(day: day, in: modelContext)
    }

    /// The day's saved meals. `meals` is a widened window around the day.
    private var todaysMeals: [MealTypeEnergy.LoggedMeal] {
        meals
            .filter { $0.loggedDay == day }
            .map { MealTypeEnergy.LoggedMeal(mealType: $0.mealType, entries: ($0.entries ?? []).map(\.loggedNutrition)) }
    }

    private func format(_ kilocalories: Double) -> String {
        energyUnit.format(kilocalories: kilocalories)
    }

    /// Where the inspector is available, a click or tap on the figure
    /// selects it, with a tinted background while selected. The figure
    /// shares a list row with the other, so the row itself has no tag. Its
    /// own buttons (Set a Goal, Connect Apple Health) still take their taps.
    @ViewBuilder
    private func selectable(_ figure: some View, as row: TodayRow, identifier: String) -> some View {
        if usesInspector {
            figure
                .padding(8)
                .background(selection == row ? Color.accentColor.opacity(0.15) : .clear, in: .rect(cornerRadius: 8))
                .contentShape(.rect)
                .onTapGesture { selection = row }
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isButton)
                // VoiceOver can't reach the tap gesture.
                .accessibilityAction(named: "Show Details") { selection = row }
                .accessibilityIdentifier(identifier)
        } else {
            figure
        }
    }

    /// Calories Remaining, or Calories Over once the day is past its goal.
    /// With no goal, Set a Goal takes the number's place.
    @ViewBuilder
    private func remainingFigure(_ summary: DaySummary?) -> some View {
        switch summary?.remaining.display ?? .noGoal {
        case .noGoal:
            SummaryFigure(title: String(localized: "Calories Remaining"), value: nil, identifier: "today-remaining", prominence: .primary) {
                setGoalButton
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

    /// Active Energy, or a note that there's none (with Connect Apple
    /// Health on iOS, when Health is available but not connected).
    private func activeEnergyFigure(_ summary: DaySummary?) -> some View {
        SummaryFigure(
            title: String(localized: "Active Energy"),
            value: summary?.activeKilocalories.map(format),
            identifier: "today-active-energy",
            prominence: .secondary
        ) {
            VStack(alignment: .leading, spacing: 8) {
                Text("No activity data")
                    .foregroundStyle(.secondary)
                #if os(iOS)
                ConnectHealthPrompt()
                #endif
            }
        }
    }

    /// Opens Settings, where the goal is set, with the gear the Settings
    /// toolbar button uses.
    @ViewBuilder
    private var setGoalButton: some View {
        #if os(macOS)
        SettingsLink { Label("Set a Goal", systemImage: "gearshape") }
            .accessibilityIdentifier("today-set-goal")
        #else
        // Borderless, so a tap on the summary row presses only this
        // button, not Connect Apple Health beside it.
        Button("Set a Goal", systemImage: "gearshape") { sheet = .settings }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("today-set-goal")
        #endif
    }
}

/// The forms Today presents from its one `.sheet(item:)`.
private enum TodaySheet: Identifiable {
    /// Add Food for today's meal of a type (`EmptyMeal.slot`).
    case addFood(EmptyMeal)
    #if os(iOS)
    /// Settings, from Set a Goal. On macOS, Set a Goal opens the Settings
    /// window instead.
    case settings
    #endif

    enum ID: Hashable {
        case addFood(EmptyMeal.ID)
        #if os(iOS)
        case settings
        #endif
    }

    var id: ID {
        switch self {
        case .addFood(let meal): .addFood(meal.id)
        #if os(iOS)
        case .settings: .settings
        #endif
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

/// A meal type's energy today, with Add Food for today's meal of the type.
private struct MealTypeRow: View {
    let row: MealTypeEnergy
    let energyUnit: EnergyUnit
    let addFood: () -> Void

    var body: some View {
        // The button keeps to the trailing edge, clear of the value, even
        // when large text stacks the name above the energy.
        HStack(spacing: 12) {
            LabeledContent(row.mealType.name, value: energy)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("today-meal-\(row.mealType.name)")
            Button(action: addFood) {
                Label("Add Food", systemImage: "plus.circle")
                    .labelStyle(.iconOnly)
            }
            .buttonStyle(.borderless)
            .help("Add Food to \(row.mealType.name)")
            .accessibilityLabel("Add Food to \(row.mealType.name)")
            .accessibilityIdentifier("today-add-\(row.mealType.name)")
        }
    }

    /// The type's energy, "≥" when some foods don't list it, as Today's
    /// nutrients show it.
    private var energy: String {
        switch row.energy {
        case .nothingLogged: String(localized: "Nothing logged")
        case .unknown: String(localized: "Energy not listed")
        case .kilocalories(let value, let atLeast): (atLeast ? "≥ " : "") + energyUnit.format(kilocalories: value)
        }
    }
}

#if os(iOS)
/// Offers to connect Apple Health when Today has no Active Energy. Shows
/// nothing once connected, or on a device without Health.
struct ConnectHealthPrompt: View {
    /// Optional, so previews without a coordinator don't crash.
    @Environment(HealthSyncCoordinator.self) private var healthSync: HealthSyncCoordinator?

    var body: some View {
        if let healthSync, healthSync.isAvailable, !healthSync.isConnected {
            Button("Connect Apple Health", systemImage: "heart") {
                Task { await healthSync.connect() }
            }
            .buttonStyle(.borderless)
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
