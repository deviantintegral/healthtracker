import HealthCore
import SwiftUI

extension BodyWeightUnit {
    /// The unit as HealthCore's weight goal text takes it.
    var goalTextUnit: SiriAnswers.WeightUnit {
        switch self {
        case .kilograms: .kilograms
        case .pounds: .pounds
        }
    }
}

extension WeightGoalSummary {
    /// "Trend 79.6 kg · 2.4 kg to go · by Mar 12", "… Projected Mar 12" or
    /// "Goal Reached · Trend 75.2 kg" (see `WeightGoalText`); `nil` when the
    /// distance isn't known. `includesTrend: false` leaves the trend out,
    /// where the screen shows it as its own figure.
    func progressText(
        unit: BodyWeightUnit, today: LoggedDay = .today, style: WeightGoalText.Style = .compact, includesTrend: Bool = true
    ) -> String? {
        WeightGoalText.progress(self, unit: unit.goalTextUnit, today: today, style: style, includesTrend: includesTrend)
    }

    /// "Down 2.4 kg from 82.0 kg" (see `WeightGoalText.change`); `nil`
    /// without a trend weight.
    func changeText(unit: BodyWeightUnit, style: WeightGoalText.Style = .compact) -> String? {
        WeightGoalText.change(self, unit: unit.goalTextUnit, style: style)
    }
}

/// The goal and how far off it is, as the Trends weight card's footer:
/// "Goal Weight 70.0 kg" with the progress line, which names the trend
/// weight, under it.
struct WeightGoalHeader: View {
    let summary: WeightGoalSummary
    let unit: BodyWeightUnit
    let identifier: String

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let goal = WeightGoalText.goal(summary.goalKilograms, unit: unit.goalTextUnit)
        let progress = summary.progressText(unit: unit)
        VStack(alignment: .leading, spacing: 2) {
            if dynamicTypeSize.isAccessibilitySize {
                Text("Goal Weight")
                Text(goal)
                    .foregroundStyle(.secondary)
            } else {
                LabeledContent("Goal Weight", value: goal)
            }
            if let progress {
                Text(progress)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        // All in the label: a Mac group element exposes no value.
        .accessibilityLabel(label(goal: goal))
        .accessibilityIdentifier(identifier)
    }

    private func label(goal: String) -> String {
        guard let progress = summary.progressText(unit: unit, style: .spoken) else {
            return String(localized: "Goal Weight \(goal)")
        }
        return String(localized: "Goal Weight \(goal), \(progress)")
    }
}

/// The top of the Weight tab: how the trend weight is doing. With a goal,
/// the trend weight, the goal, a bar from the start weight to the goal, the
/// progress line and the change since the goal was set, all one button that
/// opens My Goals. Without a goal, the trend weight and Set a Goal. The
/// numbers come from HealthCore through `WeightGoalStatus.load`.
struct WeightProgressHeader: View {
    let trendKilograms: Double?
    let summary: WeightGoalSummary?
    let unit: BodyWeightUnit
    /// Opens My Goals in Settings.
    let openGoals: () -> Void

    var body: some View {
        if let summary {
            Button(action: openGoals) {
                goalContent(summary)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            // A button is already one element; its label and value carry
            // every part, the bar's percentage included.
            .accessibilityLabel(goalLabel(summary))
            .accessibilityValue(goalValue(summary))
            .accessibilityHint("Opens My Goals in Settings.")
            .accessibilityIdentifier("weight.goalHeader")
        } else if let trendKilograms {
            trendContent(trendKilograms)
        }
    }

    private func weight(_ kilograms: Double) -> String {
        WeightGoalText.weight(kilograms, unit: unit.goalTextUnit)
    }

    // MARK: With a goal

    private func goalContent(_ summary: WeightGoalSummary) -> some View {
        let goal = String(localized: "Goal \(weight(summary.goalKilograms))")
        return VStack(alignment: .leading, spacing: 8) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    trendFigure(summary.trendKilograms)
                    Spacer(minLength: 16)
                    goalCaption(goal)
                    chevron
                }
                VStack(alignment: .leading, spacing: 4) {
                    trendFigure(summary.trendKilograms)
                    HStack {
                        goalCaption(goal)
                        Spacer()
                        chevron
                    }
                }
            }
            if summary.trendKilograms == nil {
                Text("Log your weight to see your progress.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                if let fraction = summary.progressFraction {
                    progressBar(fraction: fraction, summary: summary)
                }
                VStack(alignment: .leading, spacing: 2) {
                    if let progress = summary.progressText(unit: unit, includesTrend: false) {
                        Text(progress)
                            .font(.subheadline)
                    }
                    if let change = summary.changeText(unit: unit) {
                        Text(change)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private func trendFigure(_ trend: Double?) -> some View {
        if let trend {
            VStack(alignment: .leading, spacing: 2) {
                Text("Trend Weight")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(weight(trend))
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .accessibilityIdentifier("weight.trendValue")
            }
        }
    }

    private func goalCaption(_ goal: String) -> some View {
        Text(goal)
            .font(.headline)
            .monospacedDigit()
            .foregroundStyle(.secondary)
    }

    private var chevron: some View {
        Image(systemName: "chevron.forward")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.tertiary)
            .accessibilityHidden(true)
    }

    /// One tint in every state: the bar shows how far along, not good or bad.
    private func progressBar(fraction: Double, summary: WeightGoalSummary) -> some View {
        VStack(spacing: 2) {
            ShareBar(fraction: fraction)
                .accessibilityIdentifier("weight.goalProgressBar")
            if let start = summary.startKilograms {
                HStack {
                    Text(weight(start))
                    Spacer()
                    Text(weight(summary.goalKilograms))
                }
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
            }
        }
    }

    private func goalLabel(_ summary: WeightGoalSummary) -> String {
        let goal = weight(summary.goalKilograms)
        guard let trend = summary.trendKilograms else { return String(localized: "Goal \(goal)") }
        return String(localized: "Trend Weight \(weight(trend)), Goal \(goal)")
    }

    /// The progress and change lines in spoken form, and the bar as a
    /// percentage, so the button's one element carries every part.
    private func goalValue(_ summary: WeightGoalSummary) -> String {
        guard summary.trendKilograms != nil else { return String(localized: "Log your weight to see your progress.") }
        var parts: [String] = []
        if let progress = summary.progressText(unit: unit, style: .spoken, includesTrend: false) { parts.append(progress) }
        if let change = summary.changeText(unit: unit, style: .spoken) { parts.append(change) }
        if let fraction = summary.progressFraction {
            parts.append(String(localized: "\(fraction.formatted(.percent.precision(.fractionLength(0)))) of the way to your goal"))
        }
        return parts.joined(separator: ", ")
    }

    // MARK: Without a goal

    private func trendContent(_ trend: Double) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center) {
                trendOnlyFigure(trend)
                Spacer(minLength: 16)
                setGoalButton
            }
            VStack(alignment: .leading, spacing: 8) {
                trendOnlyFigure(trend)
                setGoalButton
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("weight.trendHeader")
    }

    private func trendOnlyFigure(_ trend: Double) -> some View {
        trendFigure(trend)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Trend Weight"))
            .accessibilityValue(weight(trend))
            .accessibilityIdentifier("weight.trendValue")
    }

    private var setGoalButton: some View {
        // Borderless, so a tap presses only this button, not the row.
        Button("Set a Goal", systemImage: "gearshape", action: openGoals)
            .buttonStyle(.borderless)
            .accessibilityIdentifier("weight.setGoal")
    }
}
