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
    /// "2.4 kg to go · by Mar 12", "2.4 kg to go · Projected Mar 12" or "Goal
    /// Reached" (see `WeightGoalText`); `nil` when the distance isn't known.
    func progressText(unit: BodyWeightUnit, today: LoggedDay = .today, style: WeightGoalText.Style = .compact) -> String? {
        WeightGoalText.progress(self, unit: unit.goalTextUnit, today: today, style: style)
    }
}

/// The goal and how far off it is, as a Weight screen header and as a Trends
/// card footer: "Goal 70.0 kg" with the progress line under it.
struct WeightGoalHeader: View {
    let summary: WeightGoalSummary
    let unit: BodyWeightUnit
    let identifier: String

    var body: some View {
        let goal = WeightGoalText.goal(summary.goalKilograms, unit: unit.goalTextUnit)
        let progress = summary.progressText(unit: unit)
        VStack(alignment: .leading, spacing: 2) {
            LabeledContent("Goal Weight", value: goal)
            if let progress {
                Text(progress)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Goal Weight \(goal)"))
        .accessibilityValue(summary.progressText(unit: unit, style: .spoken) ?? "")
        .accessibilityIdentifier(identifier)
    }
}
