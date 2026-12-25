import Charts
import HealthCore
import SwiftUI

// MARK: - Shared pieces

/// A titled card holding one chart.
struct TrendCard<Content: View>: View {
    let title: String
    let systemImage: String
    /// iPhone and iPad: a tap on the card outside its chart and buttons,
    /// which clears the chosen day. The Mac chooses by hovering instead.
    var onBackgroundTap: (() -> Void)?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: systemImage)
                .font(.headline)
                .foregroundStyle(.secondary)
            content
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        #if os(iOS)
        .modifier(BackgroundTap(action: onBackgroundTap))
        #endif
        .accessibilityElement(children: .contain)
    }
}

#if os(iOS)
/// Runs `action` on a tap anywhere on the view that no button or chart
/// inside it takes (theirs come first).
private struct BackgroundTap: ViewModifier {
    let action: (() -> Void)?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let action {
            content
                .contentShape(Rectangle())
                .onTapGesture(perform: action)
        } else {
            content
        }
    }
}
#endif

/// A card's headline figure and the caption explaining it.
private struct Headline: View {
    let value: String
    let caption: String
    let identifier: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.title2.bold())
                .monospacedDigit()
            Text(caption)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
    }
}

/// A chart's legend, always shown, and the chosen day's or week's values on
/// their own line below it.
private struct LegendAndSelection<Legend: View>: View {
    /// "weight", "calories" or "macros", for the identifiers.
    let card: String
    /// The chosen bucket's values; `nil` when none is chosen.
    let text: String?
    @Binding var selection: TrendBucket?
    @ViewBuilder let legend: Legend

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            legend
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("trends-\(card)-legend")
            #if os(macOS)
            // Hovering chooses, so the line's space is always kept: a chart
            // that moved as the pointer entered it would move out from
            // under the pointer.
            if let text {
                readout(text)
            } else {
                Text(verbatim: " ")
                    .font(.footnote.weight(.semibold))
                    .lineLimit(2, reservesSpace: true)
                    .accessibilityHidden(true)
            }
            #else
            if let text {
                HStack(alignment: .top, spacing: 8) {
                    readout(text)
                    Spacer(minLength: 0)
                    Button {
                        selection = nil
                    } label: {
                        Label("Clear Selection", systemImage: "xmark.circle.fill")
                            .labelStyle(.iconOnly)
                            // A wider target than the icon.
                            .frame(minWidth: 44, alignment: .trailing)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("trends-\(card)-clear-selection")
                }
            }
            #endif
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func readout(_ text: String) -> some View {
        Text(text)
            .font(.footnote.weight(.semibold))
            .monospacedDigit()
            #if os(macOS)
            .lineLimit(2, reservesSpace: true)
            #else
            // Whole at accessibility sizes: the axes label little there.
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
            #endif
            .accessibilityIdentifier("trends-\(card)-selection")
    }
}

/// One legend entry: a shape (so nothing depends on colour alone) and a
/// name.
private struct LegendItem: View {
    let title: String
    let systemImage: String
    let color: Color

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: systemImage)
                .foregroundStyle(color)
                .imageScale(.small)
                .accessibilityHidden(true)
            Text(title)
        }
    }
}

extension LoggedDay {
    /// Midnight starting this day in the device's time zone: the x-value
    /// charts plot it at.
    var chartDate: Date { start(in: .current) }
}

extension TrendBucket {
    /// "Tue, Nov 12" for a day, "Week of Nov 12" for a week, "November
    /// 2026" for a month.
    var title: String {
        let date = start.chartDate
        switch granularity {
        case .day:
            return date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        case .week:
            return String(localized: "Week of \(date.formatted(.dateTime.day().month(.abbreviated)))")
        case .month:
            return date.formatted(.dateTime.month(.wide).year())
        }
    }
}

extension TrendReport {
    /// Whether the range has so many buckets that point marks are drawn
    /// small: Month, Year and All.
    var hasManyBuckets: Bool { range == .month || range == .year || range == .all }

    /// The x-axis domain: every drawn bucket (`visibleBuckets`), so the
    /// three charts line up.
    var chartDomain: ClosedRange<Date> {
        let first = chartStart
        let last = visibleBuckets.last?.start ?? today
        let end: LoggedDay
        switch granularity {
        case .day: end = today.adding(days: 1)
        case .week: end = last.adding(days: 7)
        case .month: end = last.startOfNextMonth
        }
        return first.chartDate...end.chartDate
    }
}

/// The bucket the inspector shows, and how a click selects one. The cards
/// get it only while the inspector is shown.
struct TrendInspection {
    /// Marked on every chart.
    let bucket: TrendBucket?
    let select: (TrendBucket) -> Void
}

/// The inspected bucket's mark: wider than the pointer's, in the accent
/// colour.
private struct InspectedMark: ChartContent {
    let bucket: TrendBucket
    let unit: Calendar.Component

    var body: some ChartContent {
        RuleMark(x: .value("Inspected", bucket.start.chartDate, unit: unit))
            .foregroundStyle(Color.accentColor.opacity(0.6))
            .lineStyle(StrokeStyle(lineWidth: 2))
            // The inspector names it.
            .accessibilityHidden(true)
    }
}

/// Selects the day or week under the pointer: hover on the Mac, tap on
/// iOS (tap it again to clear). A tap doesn't compete with scrolling, as a
/// drag would. While the inspector is shown, a click (Mac) or tap (iPad)
/// also shows that bucket there.
private struct BucketSelection: ViewModifier {
    let report: TrendReport
    @Binding var selection: TrendBucket?
    let inspect: ((TrendBucket) -> Void)?

    func body(content: Content) -> some View {
        content.chartOverlay { proxy in
            GeometryReader { geometry in
                Rectangle()
                    .fill(.clear)
                    .contentShape(Rectangle())
                    #if os(macOS)
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let location):
                            selection = bucket(at: location, proxy: proxy, geometry: geometry)
                        case .ended:
                            selection = nil
                        }
                    }
                    .onTapGesture { location in
                        if let inspect, let clicked = bucket(at: location, proxy: proxy, geometry: geometry) {
                            inspect(clicked)
                        }
                    }
                    #else
                    .onTapGesture { location in
                        let tapped = bucket(at: location, proxy: proxy, geometry: geometry)
                        selection = tapped == selection ? nil : tapped
                        if let inspect, let tapped {
                            inspect(tapped)
                        }
                    }
                    #endif
                    // VoiceOver reads the marks themselves.
                    .accessibilityHidden(true)
            }
        }
    }

    private func bucket(at location: CGPoint, proxy: ChartProxy, geometry: GeometryProxy) -> TrendBucket? {
        guard let plotFrame = proxy.plotFrame else { return nil }
        let plot = geometry[plotFrame]
        guard location.x >= plot.minX, location.x <= plot.maxX,
              let date: Date = proxy.value(atX: location.x - plot.minX)
        else { return nil }
        return report.bucket(containing: LoggedDay(date: date, timeZone: .current))
    }
}

extension View {
    fileprivate func bucketSelection(
        _ selection: Binding<TrendBucket?>,
        in report: TrendReport,
        inspection: TrendInspection?
    ) -> some View {
        modifier(BucketSelection(report: report, selection: selection, inspect: inspection?.select))
    }
}

private let chartHeight: CGFloat = 200

/// A chart's axis labels. At accessibility sizes the system's would touch or
/// be cut, so the y-axis labels only its first and last lines, with the unit
/// at the other side, and the x-axis only its first date. The other values
/// are in the card's text, a chosen day's line and VoiceOver.
private struct TrendAxes: ViewModifier {
    let unit: String
    let granularity: TrendGranularity

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// With the year where the axis can span several: the only label can't
    /// leave it to the others.
    private var firstDateFormat: Date.FormatStyle {
        switch granularity {
        case .day: .dateTime.month(.abbreviated).day()
        case .week: .dateTime.month(.abbreviated)
        case .month: .dateTime.month(.abbreviated).year()
        }
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            content
                .chartXAxis {
                    AxisMarks { value in
                        AxisGridLine()
                        AxisTick()
                        if value.index == 0, let date = value.as(Date.self) {
                            AxisValueLabel(collisionResolution: .disabled) {
                                Text(date, format: firstDateFormat)
                                    .fixedSize()
                            }
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks { value in
                        AxisGridLine()
                        if value.index == 0 || value.index == value.count - 1 {
                            AxisValueLabel()
                        }
                    }
                }
                .chartYAxisLabel(unit, position: .top, alignment: .leading)
        } else {
            content.chartYAxisLabel(unit)
        }
    }
}

extension View {
    fileprivate func trendAxes(unit: String, granularity: TrendGranularity) -> some View {
        modifier(TrendAxes(unit: unit, granularity: granularity))
    }
}

// MARK: - Weight

struct WeightCard: View {
    let report: TrendReport
    /// The weight goal's progress; `nil` without a goal.
    var goalSummary: WeightGoalSummary?
    let unit: BodyWeightUnit
    @Binding var newItem: NewItem?
    var inspection: TrendInspection?
    @State private var selection: TrendBucket?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let trendColor = Color.indigo
    private let readingColor = Color.secondary
    private let goalColor = Color.orange

    var body: some View {
        let weight = report.weight
        TrendCard(title: AppSection.weight.title, systemImage: AppSection.weight.systemImage, onBackgroundTap: { selection = nil }) {
            if !weight.hasAnyWeighIns {
                ContentUnavailableView {
                    Label("No Weights", systemImage: AppSection.weight.systemImage)
                } description: {
                    Text("Log your weight to track it over time.")
                } actions: {
                    newWeightButton
                }
                .accessibilityIdentifier("trends-no-weights")
            } else if !weight.hasWeighInsInRange {
                ContentUnavailableView {
                    Label("No Recent Weights", systemImage: AppSection.weight.systemImage)
                } description: {
                    Text("No weigh-ins \(report.range.periodPhrase).")
                } actions: {
                    newWeightButton
                }
                .accessibilityIdentifier("trends-no-recent-weights")
            } else {
                Headline(
                    value: weight.change.map(unit.format(changeInKilograms:)) ?? "–",
                    caption: String(localized: "Trend \(report.range.periodPhrase)"),
                    identifier: "trends-weight-headline"
                )
                LegendAndSelection(card: "weight", text: selectionText, selection: $selection) {
                    AdaptiveRow(spacing: 12) {
                        LegendItem(
                            title: readingsTitle,
                            systemImage: "circle.fill",
                            color: readingColor
                        )
                        LegendItem(title: String(localized: "Trend"), systemImage: "line.diagonal", color: trendColor)
                        // Named on the line itself at other sizes.
                        if dynamicTypeSize.isAccessibilitySize, weight.goalKilograms != nil, weight.goalEdge == nil {
                            LegendItem(title: String(localized: "Goal Weight"), systemImage: "line.horizontal.3", color: goalColor)
                        }
                    }
                }
                chart
                // Over the plot at other sizes, where it fits.
                if dynamicTypeSize.isAccessibilitySize {
                    goalEdgeLabel
                }
                if let goalSummary {
                    WeightGoalHeader(summary: goalSummary, unit: unit, identifier: "trends.weightGoalSummary")
                }
            }
        }
    }

    private var newWeightButton: some View {
        Button("Log Weight") { newItem = .weight }
            .accessibilityIdentifier("trends-new-weight")
    }

    private var chart: some View {
        let weight = report.weight
        let xUnit = report.granularity.bucketUnit
        return Chart {
            ForEach(weight.readings.filter { report.isVisible($0.bucket) }) { reading in
                PointMark(
                    x: .value("Date", reading.bucket.start.chartDate, unit: xUnit),
                    y: .value("Weight", unit.value(fromKilograms: reading.kilograms))
                )
                .symbol(.circle)
                .symbolSize(report.range == .week ? 50 : 24)
                .foregroundStyle(readingColor)
                .accessibilityLabel(reading.bucket.title)
                .accessibilityValue(unit.format(kilograms: reading.kilograms))
            }
            ForEach(weight.trend.filter { report.isVisible($0.bucket) }) { point in
                LineMark(
                    x: .value("Date", point.bucket.start.chartDate, unit: xUnit),
                    y: .value("Weight", unit.value(fromKilograms: point.kilograms)),
                    series: .value("Series", "Trend")
                )
                .interpolationMethod(.monotone)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .foregroundStyle(trendColor)
                .accessibilityLabel(String(localized: "Trend, \(point.bucket.title)"))
                .accessibilityValue(unit.format(kilograms: point.kilograms))
            }
            // Left off the axis (`goalEdge`), the goal is named at that edge instead.
            if let goal = weight.goalKilograms, weight.goalEdge == nil {
                RuleMark(y: .value("Goal Weight", unit.value(fromKilograms: goal)))
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    .foregroundStyle(goalColor)
                    .annotation(position: .top, alignment: .trailing, spacing: 2) {
                        // Too wide for the plot at accessibility sizes: the
                        // legend names the line there.
                        if !dynamicTypeSize.isAccessibilitySize {
                            Text("Goal Weight")
                                .font(.caption2)
                                .foregroundStyle(goalColor)
                        }
                    }
                    .accessibilityLabel(String(localized: "Goal Weight"))
                    .accessibilityValue(unit.format(kilograms: goal))
                    .accessibilityIdentifier("trends.weightGoalLine")
            }
            if let inspected = inspection?.bucket {
                InspectedMark(bucket: inspected, unit: xUnit)
            }
            if let selection {
                RuleMark(x: .value("Selected", selection.start.chartDate, unit: xUnit))
                    .foregroundStyle(Color.secondary.opacity(0.35))
            }
        }
        .chartXScale(domain: report.chartDomain)
        // HealthCore decides the axis with a goal (the data, and the goal
        // when it's near or the range is long); without one it fits the data.
        .modifier(WeightYScale(range: weight.chartRangeKilograms.map {
            unit.value(fromKilograms: $0.lowerBound)...unit.value(fromKilograms: $0.upperBound)
        }))
        .trendAxes(unit: unit.rawValue, granularity: report.granularity)
        .bucketSelection($selection, in: report, inspection: inspection)
        // Where the plot is, for the edge label drawn over it below.
        .chartOverlay { proxy in
            Color.clear
                .preference(key: PlotFrameKey.self, value: proxy.plotFrame)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .frame(height: chartHeight)
        .accessibilityLabel(String(localized: "Weight trend"))
        .accessibilityValue(accessibilitySummary)
        .accessibilityIdentifier("trends-weight-chart")
        // Outside the chart's own accessibility element, whose label and
        // identifier would replace the edge label's.
        .overlayPreferenceValue(PlotFrameKey.self) { plotFrame in
            if let plotFrame, let edge = weight.goalEdge, !dynamicTypeSize.isAccessibilitySize {
                GeometryReader { geometry in
                    let plot = geometry[plotFrame]
                    goalEdgeLabel
                        .padding(4)
                        // Leading: a weight moving towards the goal ends
                        // in the trailing corner on that side.
                        .frame(width: plot.width, height: plot.height, alignment: edge == .below ? .bottomLeading : .topLeading)
                        .offset(x: plot.minX, y: plot.minY)
                }
                // Taps and the pointer go to the chart beneath.
                .allowsHitTesting(false)
            }
        }
    }

    /// The goal's name and value, when it's off the y-axis.
    @ViewBuilder
    private var goalEdgeLabel: some View {
        if let goal = report.weight.goalKilograms, let edge = report.weight.goalEdge {
            GoalEdgeLabel(edge: edge, weight: unit.format(kilograms: goal), color: goalColor)
        }
    }

    /// What a point on the chart is.
    private var readingsTitle: String {
        switch report.granularity {
        case .day: String(localized: "Weigh-ins")
        case .week: String(localized: "Weekly average")
        case .month: String(localized: "Monthly average")
        }
    }

    private var selectionText: String? {
        guard let selection else { return nil }
        let values = report.weight.selection(for: selection)
        var parts = [selection.title]
        if !values.weighIns.isEmpty {
            let readings = values.weighIns.map(unit.format(kilograms:)).formatted(.list(type: .and, width: .narrow))
            parts.append(report.granularity == .day ? readings : String(localized: "Average \(readings)"))
        }
        if let trend = values.trendKilograms {
            parts.append(String(localized: "Trend \(unit.format(kilograms: trend))"))
        }
        return parts.joined(separator: " · ")
    }

    private var accessibilitySummary: String {
        guard let change = report.weight.change else { return "" }
        let amount = unit.format(kilograms: abs(change))
        if change < 0 {
            return String(localized: "Trend down \(amount) \(report.range.periodPhrase)")
        } else if change > 0 {
            return String(localized: "Trend up \(amount) \(report.range.periodPhrase)")
        }
        return String(localized: "Trend unchanged \(report.range.periodPhrase)")
    }
}

/// The weight chart's plot area, passed up from the chart's overlay.
private struct PlotFrameKey: SwiftUI.PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

/// Names a Goal Weight that is off the weight chart's y-axis, at the edge it
/// lies beyond. The arrow is decoration: VoiceOver gets the direction in words.
private struct GoalEdgeLabel: View {
    let edge: WeightGoalEdge
    /// The formatted Goal Weight, as "75.0 kg".
    let weight: String
    let color: Color

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: edge == .below ? "arrow.down" : "arrow.up")
            Text("Goal Weight \(weight)")
        }
        .font(.caption2)
        .foregroundStyle(color)
        // The capsule sets it off from the plot. At accessibility sizes it's
        // under the chart, on the card.
        .padding(.horizontal, dynamicTypeSize.isAccessibilitySize ? 0 : 5)
        .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 0 : 2)
        .background(.background.secondary.opacity(dynamicTypeSize.isAccessibilitySize ? 0 : 1), in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            edge == .below
                ? String(localized: "Goal Weight \(weight), below the chart")
                : String(localized: "Goal Weight \(weight), above the chart")
        )
        .accessibilityIdentifier("trends.weightGoalEdge")
    }
}

/// The weight chart's y-axis: `range` (in the display unit) when there is a
/// goal, else fitted to the data without forcing zero.
private struct WeightYScale: ViewModifier {
    let range: ClosedRange<Double>?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let range {
            content.chartYScale(domain: range)
        } else {
            content.chartYScale(domain: .automatic(includesZero: false))
        }
    }
}

// MARK: - Calories

struct CaloriesCard: View {
    let report: TrendReport
    let unit: EnergyUnit
    var inspection: TrendInspection?
    @State private var selection: TrendBucket?
    #if os(iOS)
    @State private var settingsShown = false
    #else
    @Environment(\.openSettings) private var openSettings
    @Environment(SettingsSelection.self) private var settingsSelection: SettingsSelection?
    #endif

    private let eatenColor = Color.orange
    private let budgetColor = Color.green
    private let goalColor = Color.secondary

    var body: some View {
        let calories = report.calories
        TrendCard(title: String(localized: "Calories"), systemImage: "flame", onBackgroundTap: { selection = nil }) {
            Headline(value: headlineValue, caption: headlineCaption, identifier: "trends-calories-headline")
            LegendAndSelection(card: "calories", text: selectionText, selection: $selection) {
                AdaptiveRow(spacing: 12) {
                    LegendItem(title: String(localized: "Eaten"), systemImage: "square.fill", color: eatenColor)
                    if calories.hasGoal {
                        LegendItem(title: String(localized: "Budget"), systemImage: "circle.fill", color: budgetColor)
                        LegendItem(title: String(localized: "Daily Goal"), systemImage: "line.horizontal.3", color: goalColor)
                    }
                }
            }
            chart
            if calories.hasGoal {
                Text("Budget is your Daily Goal plus Active Energy.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("trends-calories-budget-note")
            } else {
                HStack {
                    Text("Set a calorie goal to compare.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Spacer()
                    setGoalButton
                }
            }
        }
    }

    @ViewBuilder
    private var setGoalButton: some View {
        #if os(macOS)
        Button("Set Goal…") {
            settingsSelection?.pane = .myGoals
            openSettings()
        }
            .accessibilityIdentifier("trends-set-goal")
        #else
        Button("Set Goal…") { settingsShown = true }
            .accessibilityIdentifier("trends-set-goal")
            .sheet(isPresented: $settingsShown) { SettingsView(initialPane: .myGoals).countsAsOpenForm() }
        #endif
    }

    private var chart: some View {
        let points = report.calories.points.filter { report.isVisible($0.bucket) }
        let xUnit = report.granularity.bucketUnit
        return Chart {
            ForEach(points.filter { $0.eatenKilocalories != nil }) { point in
                BarMark(
                    x: .value("Date", point.bucket.start.chartDate, unit: xUnit),
                    y: .value("Eaten", unit.value(fromKilocalories: point.eatenKilocalories!))
                )
                .foregroundStyle(eatenColor.gradient)
                .accessibilityLabel(String(localized: "Eaten, \(point.bucket.title)"))
                .accessibilityValue(unit.format(kilocalories: point.eatenKilocalories!))
            }
            ForEach(points.filter { $0.budgetKilocalories != nil }) { point in
                LineMark(
                    x: .value("Date", point.bucket.start.chartDate, unit: xUnit),
                    y: .value("Calories", unit.value(fromKilocalories: point.budgetKilocalories!)),
                    series: .value("Series", "Budget")
                )
                .foregroundStyle(budgetColor)
                .lineStyle(StrokeStyle(lineWidth: 2))
                .symbol(.circle)
                .symbolSize(report.hasManyBuckets ? 14 : 30)
                .accessibilityLabel(String(localized: "Budget, \(point.bucket.title)"))
                .accessibilityValue(unit.format(kilocalories: point.budgetKilocalories!))
            }
            ForEach(points.filter { $0.goalKilocalories != nil }) { point in
                LineMark(
                    x: .value("Date", point.bucket.start.chartDate, unit: xUnit),
                    y: .value("Calories", unit.value(fromKilocalories: point.goalKilocalories!)),
                    series: .value("Series", "Daily Goal")
                )
                .interpolationMethod(.stepCenter)
                .foregroundStyle(goalColor)
                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                .accessibilityLabel(String(localized: "Daily Goal, \(point.bucket.title)"))
                .accessibilityValue(unit.format(kilocalories: point.goalKilocalories!))
            }
            if let inspected = inspection?.bucket {
                InspectedMark(bucket: inspected, unit: xUnit)
            }
            if let selection {
                RuleMark(x: .value("Selected", selection.start.chartDate, unit: xUnit))
                    .foregroundStyle(Color.secondary.opacity(0.35))
            }
        }
        .chartXScale(domain: report.chartDomain)
        .trendAxes(unit: unit.rawValue, granularity: report.granularity)
        .bucketSelection($selection, in: report, inspection: inspection)
        .frame(height: chartHeight)
        .accessibilityLabel(String(localized: "Calories eaten against budget"))
        .accessibilityValue("\(headlineValue), \(headlineCaption)")
        .accessibilityIdentifier("trends-calories-chart")
    }

    private var headlineValue: String {
        let summary = report.calories.summary
        guard let eaten = summary.averageEatenKilocalories else { return "–" }
        guard let budget = summary.averageBudgetKilocalories else { return unit.format(kilocalories: eaten) }
        return String(localized: "\(unit.format(kilocalories: eaten)) of \(unit.format(kilocalories: budget))")
    }

    private var headlineCaption: String {
        let summary = report.calories.summary
        if summary.averageEatenKilocalories == nil {
            return String(localized: "Only today is logged so far")
        }
        guard summary.averageBudgetKilocalories != nil else {
            return String(localized: "Average eaten per logged day")
        }
        return String(localized: "Daily average eaten of budget · On budget \(summary.daysOnBudget) of \(summary.daysWithBudget) days")
    }

    private var selectionText: String? {
        guard let selection, let point = report.calories.point(containing: selection.start) else { return nil }
        var parts = [selection.title]
        parts.append(point.eatenKilocalories.map { String(localized: "Eaten \(unit.format(kilocalories: $0))") } ?? String(localized: "Nothing logged"))
        if let budget = point.budgetKilocalories {
            parts.append(String(localized: "Budget \(unit.format(kilocalories: budget))"))
        }
        if let goal = point.goalKilocalories {
            parts.append(String(localized: "Daily Goal \(unit.format(kilocalories: goal))"))
        }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Macros

extension Macro {
    var title: String {
        switch self {
        case .protein: String(localized: "Protein")
        case .carbohydrate: String(localized: "Carbohydrate")
        case .fat: String(localized: "Fat")
        }
    }

    var color: Color {
        switch self {
        case .protein: .purple
        case .carbohydrate: .teal
        case .fat: .orange
        }
    }

    /// Each macro has its own symbol and dash pattern as well as colour.
    var symbol: BasicChartSymbolShape {
        switch self {
        case .protein: .circle
        case .carbohydrate: .square
        case .fat: .triangle
        }
    }

    var legendImage: String {
        switch self {
        case .protein: "circle.fill"
        case .carbohydrate: "square.fill"
        case .fat: "triangle.fill"
        }
    }

    var strokeStyle: StrokeStyle {
        switch self {
        case .protein: StrokeStyle(lineWidth: 2)
        case .carbohydrate: StrokeStyle(lineWidth: 2, dash: [6, 3])
        case .fat: StrokeStyle(lineWidth: 2, dash: [2, 3])
        }
    }
}

struct MacrosCard: View {
    let report: TrendReport
    var inspection: TrendInspection?
    @State private var selection: TrendBucket?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// About the width and height of a "≥" at accessibility sizes.
    @ScaledMetric(relativeTo: .caption2) private var lowerBoundMarkSize: CGFloat = 8

    var body: some View {
        TrendCard(title: String(localized: "Macros"), systemImage: "chart.pie", onBackgroundTap: { selection = nil }) {
            LegendAndSelection(card: "macros", text: selectionText, selection: $selection) {
                AdaptiveRow(spacing: 12) {
                    ForEach(Macro.allCases) { macro in
                        LegendItem(title: macro.title, systemImage: macro.legendImage, color: macro.color)
                    }
                }
            }
            chart
            if hasIncompleteDays {
                Text("≥ marks days where some foods don’t list that macro, so the amount is at least this much.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            shares
        }
    }

    private var hasIncompleteDays: Bool {
        report.macros.points.contains { !$0.incomplete.isEmpty }
    }

    private var chart: some View {
        let logged = report.macros.points.filter { $0.isLogged && report.isVisible($0.bucket) }
        let xUnit = report.granularity.bucketUnit
        return Chart {
            ForEach(Macro.allCases) { macro in
                ForEach(logged) { point in
                    LineMark(
                        x: .value("Date", point.bucket.start.chartDate, unit: xUnit),
                        y: .value("Grams", point.grams[macro] ?? 0),
                        series: .value("Macro", macro.title)
                    )
                    .foregroundStyle(macro.color)
                    .lineStyle(macro.strokeStyle)
                    .symbol(macro.symbol)
                    .symbolSize(report.hasManyBuckets ? 16 : 30)
                    .accessibilityLabel(String(localized: "\(macro.title), \(point.bucket.title)"))
                    .accessibilityValue(gramsText(point, macro))
                }
                // "≥" just above points that are lower bounds, drawn as the
                // point's symbol. Only those points get a view, which keeps
                // the view tree small; the line's own mark already carries
                // the value for VoiceOver.
                if !dynamicTypeSize.isAccessibilitySize {
                    ForEach(logged.filter { $0.incomplete.contains(macro) }) { point in
                        PointMark(
                            x: .value("Date", point.bucket.start.chartDate, unit: xUnit),
                            y: .value("Grams", point.grams[macro] ?? 0)
                        )
                        .symbol {
                            Text("≥")
                                .font(.caption2.bold())
                                .foregroundStyle(macro.color)
                                .offset(y: -11)
                        }
                        .accessibilityHidden(true)
                    }
                }
            }
            if let inspected = inspection?.bucket {
                InspectedMark(bucket: inspected, unit: xUnit)
            }
            if let selection {
                RuleMark(x: .value("Selected", selection.start.chartDate, unit: xUnit))
                    .foregroundStyle(Color.secondary.opacity(0.35))
            }
        }
        .chartXScale(domain: report.chartDomain)
        .trendAxes(unit: "g", granularity: report.granularity)
        .bucketSelection($selection, in: report, inspection: inspection)
        .chartOverlay { proxy in
            if dynamicTypeSize.isAccessibilitySize {
                largerTextLowerBoundMarks(of: logged, proxy: proxy)
            }
        }
        .frame(height: chartHeight)
        .accessibilityLabel(String(localized: "Protein, carbohydrate and fat in grams"))
        .accessibilityValue(sharesSummary)
        .accessibilityIdentifier("trends-macros-chart")
    }

    /// The "≥" marks at accessibility sizes. A day has one, above the highest
    /// of its lower bounds, in that macro's colour, or in no macro's when it
    /// stands for several. A day too close to the last mark for its own shares
    /// it. Choosing a day says which of its macros are lower bounds.
    /// Drawn over the chart, because a mark's symbol is cut to a size too
    /// small for this text.
    private func largerTextLowerBoundMarks(of logged: [MacroPoint], proxy: ChartProxy) -> some View {
        GeometryReader { geometry in
            if let plotFrame = proxy.plotFrame {
                let plot = geometry[plotFrame]
                ForEach(lowerBoundMarks(of: logged, proxy: proxy)) { mark in
                    Text("≥")
                        .font(.caption2.bold())
                        .foregroundStyle(mark.color)
                        .fixedSize()
                        .position(x: plot.minX + mark.x, y: plot.minY + mark.y)
                }
            }
        }
        // Taps go to the chart, and the line's marks carry the values for
        // VoiceOver.
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private struct LowerBoundMark: Identifiable {
        let x: CGFloat
        let y: CGFloat
        let color: Color

        var id: CGFloat { x }
    }

    /// Where each "≥" goes in the plot, at least a mark's width apart and
    /// clear of the unit above the plot.
    private func lowerBoundMarks(of logged: [MacroPoint], proxy: ChartProxy) -> [LowerBoundMark] {
        var marks: [LowerBoundMark] = []
        for point in logged where !point.incomplete.isEmpty {
            let macros = Macro.allCases.filter(point.incomplete.contains)
            let grams = macros.compactMap { point.grams[$0] }.max() ?? 0
            guard let x = middle(of: point.bucket, proxy: proxy), let y = proxy.position(forY: grams) else { continue }
            if let last = marks.last, x - last.x < lowerBoundMarkSize { continue }
            marks.append(LowerBoundMark(
                x: x,
                y: max(y - lowerBoundMarkSize, lowerBoundMarkSize / 2),
                color: macros.count == 1 ? macros[0].color : .primary
            ))
        }
        return marks
    }

    /// Where the chart draws a bucket's point: midway between its start and
    /// the next one's.
    private func middle(of bucket: TrendBucket, proxy: ChartProxy) -> CGFloat? {
        let next = switch bucket.granularity {
        case .day: bucket.start.adding(days: 1)
        case .week: bucket.start.adding(days: 7)
        case .month: bucket.start.startOfNextMonth
        }
        guard let start = proxy.position(forX: bucket.start.chartDate), let end = proxy.position(forX: next.chartDate) else { return nil }
        return (start + end) / 2
    }

    @ViewBuilder
    private var shares: some View {
        let shares = report.macros.shares
        if !shares.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("Average share of calories")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                AdaptiveRow(alignment: .firstTextBaseline) {
                    ForEach(Macro.allCases) { macro in
                        VStack(alignment: .leading, spacing: 2) {
                            Text((shares[macro] ?? 0).formatted(.percent.precision(.fractionLength(0))))
                                .font(.title3.bold())
                                .monospacedDigit()
                            Label(macro.title, systemImage: macro.legendImage)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    }
                }
                .accessibilityIdentifier("trends-macro-shares")
            }
        }
    }

    private func gramsText(_ point: MacroPoint, _ macro: Macro) -> String {
        let grams = (point.grams[macro] ?? 0).formatted(.number.precision(.fractionLength(0)))
        return (point.incomplete.contains(macro) ? "≥ " : "") + "\(grams) g"
    }

    private var sharesSummary: String {
        report.macros.shares.isEmpty ? "" : Macro.allCases.map { macro in
            "\(macro.title) \((report.macros.shares[macro] ?? 0).formatted(.percent.precision(.fractionLength(0))))"
        }.joined(separator: ", ")
    }

    private var selectionText: String? {
        guard let selection, let point = report.macros.point(containing: selection.start) else { return nil }
        guard point.isLogged else { return "\(selection.title) · \(String(localized: "Nothing logged"))" }
        let values = Macro.allCases.map { "\($0.title) \(gramsText(point, $0))" }
        return ([selection.title] + values).joined(separator: " · ")
    }
}
