import Foundation

/// The watch's Quick Calories screen: the energy of one serving, typed on a
/// number pad in the iPhone's energy unit, and how many servings, set with
/// its − and + buttons. It makes the `QuickCalories` the log request
/// carries, within `QuickCalories`' own limits. The watch enters no name or
/// macros: the entry is named "Quick Calories", and the iPhone can edit it
/// afterwards.
public struct WatchQuickCaloriesEntry: Hashable, Sendable {
    /// Whole servings only. For part of a serving, type its energy.
    public static let servingsRange = 1...Int(QuickCalories.maximumServings)

    public let unit: EnergyUnit
    /// The digits typed so far, with no leading zero; empty before any.
    public private(set) var digits = ""
    public var servings = 1

    public init(unit: EnergyUnit) {
        self.unit = unit
    }

    /// The typed energy of one serving in `unit`, or `nil` before any digit.
    public var energy: Double? {
        digits.isEmpty ? nil : Double(digits)
    }

    /// Whether the pad's key for `digit` does anything: a leading zero
    /// doesn't, nor does a digit that takes the energy past the limit.
    public func accepts(digit: Int) -> Bool {
        guard (0...9).contains(digit), let value = Double(digits + String(digit)), value > 0 else { return false }
        return QuickCalories(energyKilocalories: unit.kilocalories(from: value)).isValid
    }

    /// Types `digit`, if the pad accepts it.
    public mutating func type(digit: Int) {
        guard accepts(digit: digit) else { return }
        digits += String(digit)
    }

    public mutating func deleteLastDigit() {
        guard !digits.isEmpty else { return }
        digits.removeLast()
    }

    /// Whether − has a serving to take away.
    public var canRemoveServing: Bool {
        servings > Self.servingsRange.lowerBound
    }

    /// Whether + has room for another serving.
    public var canAddServing: Bool {
        servings < Self.servingsRange.upperBound
    }

    public mutating func removeServing() {
        guard canRemoveServing else { return }
        servings -= 1
    }

    public mutating func addServing() {
        guard canAddServing else { return }
        servings += 1
    }

    /// What Log sends, or `nil` until there's an energy to log.
    public var quickCalories: QuickCalories? {
        guard let energy else { return nil }
        let value = QuickCalories(energyKilocalories: unit.kilocalories(from: energy), servings: Double(servings))
        return value.isValid ? value : nil
    }

    /// The typed energy with its unit, for example "250 kcal"; "0 kcal"
    /// before any digit.
    public func energyText(locale: Locale = .current) -> String {
        Self.text(energy ?? 0, unit: unit, locale: locale)
    }

    /// The servings, counted: "1 serving" or "3 servings".
    public var servingsText: String {
        servings == 1 ? "1 serving" : "\(servings) servings"
    }

    /// The energy of all the servings, for example "750 kcal"; `nil` before
    /// any digit.
    public func totalEnergyText(locale: Locale = .current) -> String? {
        energy.map { Self.text($0 * Double(servings), unit: unit, locale: locale) }
    }

    /// The line under the servings when there's more than one: "Total 750
    /// kcal". `nil` for one serving, whose total is the typed energy.
    public func totalLine(locale: Locale = .current) -> String? {
        guard servings > 1, let total = totalEnergyText(locale: locale) else { return nil }
        return "Total \(total)"
    }

    /// A value already in `unit`, so what was typed is shown digit for
    /// digit (a kJ value isn't converted to kcal and back).
    private static func text(_ value: Double, unit: EnergyUnit, locale: Locale) -> String {
        "\(value.formatted(.number.precision(.fractionLength(0)).locale(locale))) \(unit.rawValue)"
    }
}
