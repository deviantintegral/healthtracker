import HealthCore
import SwiftUI

/// Quick Calories on the watch: a number pad for the energy of one serving,
/// in the iPhone's energy unit, and below it a stepper for the servings.
/// Log sends the request and closes the sheet; what became of it, and its
/// Undo, show on the Log page. The watch enters no name or macros, so the
/// entry is named "Quick Calories"; the iPhone can edit it. The rules
/// (which digits the pad takes, the limits, the text) are HealthCore's
/// `WatchQuickCaloriesEntry`.
struct QuickCaloriesSheet: View {
    @Environment(WatchSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var entry: WatchQuickCaloriesEntry

    init(unit: EnergyUnit) {
        _entry = State(initialValue: WatchQuickCaloriesEntry(unit: unit))
    }

    var body: some View {
        NavigationStack {
            // Scrolls, so the pad never has to fit: a small watch or larger
            // text pushes the servings below it.
            ScrollView {
                VStack(spacing: 6) {
                    Text(entry.energyText())
                        .font(.system(.title2, design: .rounded).bold())
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        // Dimmed until a digit is typed: "0 kcal" isn't a value.
                        .foregroundStyle(entry.energy == nil ? HierarchicalShapeStyle.secondary : .primary)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("Energy")
                        .accessibilityValue(entry.energyText())
                        .accessibilityIdentifier("watch-quick-energy")
                    NumberPad(entry: $entry)
                    Stepper(value: $entry.servings, in: WatchQuickCaloriesEntry.servingsRange) {
                        Text(entry.servingsText)
                    }
                    .accessibilityLabel("Servings")
                    .accessibilityValue(entry.servingsText)
                    .accessibilityIdentifier("watch-quick-servings")
                    .padding(.top, 4)
                    if let total = entry.totalLine() {
                        Text(total)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("watch-quick-total")
                    }
                }
            }
            .navigationTitle("Quick Calories")
            .toolbar {
                // In the bar, so Log is in reach without scrolling past
                // the pad.
                ToolbarItem(placement: .confirmationAction) {
                    Button("Log", action: log)
                        .disabled(entry.quickCalories == nil)
                        .accessibilityHint(logHint)
                        .accessibilityIdentifier("watch-quick-log")
                }
            }
        }
    }

    /// "Logs 855 kcal to the current meal", as a food row's hint reads.
    private var logHint: Text {
        if let total = entry.totalEnergyText() {
            Text("Logs \(total) to the current meal")
        } else {
            Text(verbatim: "")
        }
    }

    private func log() {
        guard let value = entry.quickCalories, let energy = entry.totalEnergyText() else { return }
        session.logQuickCalories(value, energyText: energy)
        dismiss()
    }
}

/// The digits 1 to 9, then 0 and Delete. A key the entry wouldn't take
/// (a leading zero, a digit past the limit) is disabled.
private struct NumberPad: View {
    @Binding var entry: WatchQuickCaloriesEntry

    private static let rows = [[1, 2, 3], [4, 5, 6], [7, 8, 9]]

    var body: some View {
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            ForEach(Self.rows, id: \.self) { row in
                GridRow {
                    ForEach(row, id: \.self) { digit in
                        key(digit)
                    }
                }
            }
            GridRow {
                // Nothing under the 7.
                Color.clear
                    .gridCellUnsizedAxes([.horizontal, .vertical])
                key(0)
                Button {
                    entry.deleteLastDigit()
                } label: {
                    Image(systemName: "delete.left")
                }
                .disabled(entry.digits.isEmpty)
                .accessibilityLabel("Delete")
                .accessibilityIdentifier("watch-quick-delete")
            }
        }
        .buttonStyle(PadKeyStyle())
    }

    private func key(_ digit: Int) -> some View {
        Button {
            entry.type(digit: digit)
        } label: {
            Text(digit, format: .number)
        }
        .disabled(!entry.accepts(digit: digit))
        .accessibilityIdentifier("watch-quick-key-\(digit)")
    }
}

/// A pad key: a rounded rectangle as wide as its column, shorter than the
/// system's bordered button so four rows fit on most watches.
private struct PadKeyStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        configuration.label
            .font(.system(.title3, design: .rounded).weight(.medium))
            .monospacedDigit()
            .frame(maxWidth: .infinity, minHeight: 32)
            .background(.quaternary, in: shape)
            .contentShape(shape)
            .opacity(isEnabled ? (configuration.isPressed ? 0.6 : 1) : 0.4)
    }
}
