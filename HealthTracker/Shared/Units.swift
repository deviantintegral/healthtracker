import Foundation
import HealthCore

/// Display units for body weight. Storage is always kilograms.
enum BodyWeightUnit: String, CaseIterable, Identifiable {
    case kilograms = "kg"
    case pounds = "lb"

    var id: Self { self }

    var title: String {
        switch self {
        case .kilograms: String(localized: "Kilograms (kg)")
        case .pounds: String(localized: "Pounds (lb)")
        }
    }

    var unit: UnitMass {
        switch self {
        case .kilograms: .kilograms
        case .pounds: .pounds
        }
    }

    /// Pounds in the US measurement system, kilograms elsewhere.
    static var localeDefault: BodyWeightUnit {
        Locale.current.measurementSystem == .us ? .pounds : .kilograms
    }

    /// The stored preference, for code outside a view (views use
    /// `@AppStorage`).
    static var current: BodyWeightUnit {
        UserDefaults.standard.string(forKey: PreferenceKey.bodyWeightUnit).flatMap(Self.init(rawValue:)) ?? .localeDefault
    }

    func value(fromKilograms kilograms: Double) -> Double {
        Measurement(value: kilograms, unit: UnitMass.kilograms).converted(to: unit).value
    }

    func kilograms(from value: Double) -> Double {
        Measurement(value: value, unit: unit).converted(to: .kilograms).value
    }

    func format(kilograms: Double) -> String {
        Measurement(value: value(fromKilograms: kilograms), unit: unit)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(1))))
    }

    /// Formats a change in weight with its sign, for example "−1.8 kg".
    func format(changeInKilograms kilograms: Double) -> String {
        Measurement(value: value(fromKilograms: kilograms), unit: unit)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(1)).sign(strategy: .always(includingZero: false))))
    }
}

extension EnergyUnit: @retroactive Identifiable {
    public var id: Self { self }

    var title: String {
        switch self {
        case .kilocalories: String(localized: "Calories (kcal)")
        case .kilojoules: String(localized: "Kilojoules (kJ)")
        }
    }

    /// Kilojoules where food labels lead with them (Australia, New Zealand),
    /// Calories elsewhere.
    static var localeDefault: EnergyUnit {
        switch Locale.current.region?.identifier {
        case "AU", "NZ": .kilojoules
        default: .kilocalories
        }
    }

    /// The stored preference, for code outside a view (views use
    /// `@AppStorage`).
    static var current: EnergyUnit {
        UserDefaults.standard.string(forKey: PreferenceKey.energyUnit).flatMap(Self.init(rawValue:)) ?? .localeDefault
    }

    /// Formats a stored kcal value in this unit, for example "1,850 kcal".
    func format(kilocalories: Double) -> String {
        let value = value(fromKilocalories: kilocalories)
        return "\(value.formatted(.number.precision(.fractionLength(0)))) \(rawValue)"
    }
}

/// `@AppStorage` keys for display preferences. They're kept out of SwiftData,
/// which avoids a CloudKit schema change. The two units sync through iCloud
/// key-value storage when iCloud sync is on (`PreferenceMirror`); reminder
/// settings stay on each device.
enum PreferenceKey {
    static let bodyWeightUnit = "bodyWeightUnit"
    static let energyUnit = "energyUnit"
    /// Logging reminders (iOS): `ReminderSettings` as JSON.
    static let reminderSettings = "reminderSettings"
    /// The welcome and screen tips (`OnboardingSettings` as JSON). Device-local:
    /// never mirrored to iCloud and never in a backup.
    static let onboarding = "onboarding"

    /// UI tests start from the locale defaults, with every reminder off.
    static func resetForUITesting() {
        UserDefaults.standard.removeObject(forKey: bodyWeightUnit)
        UserDefaults.standard.removeObject(forKey: energyUnit)
        UserDefaults.standard.removeObject(forKey: reminderSettings)
        UserDefaults.standard.removeObject(forKey: onboarding)
    }
}

extension EntryAmount {
    /// How an amount reads in lists: "1 slice (35 g)" for one of a size,
    /// "1.5 × 1 slice (35 g)", "60 g" or "250 ml". One of a size reads as
    /// its name, as Siri says it (`SiriAnswers.amount`).
    var displayText: String {
        switch self {
        case .servings(let count, let name): count == 1 ? name : "\(count.formatted()) × \(name)"
        case .grams(let grams): "\(grams.formatted()) g"
        case .milliliters(let ml): "\(ml.formatted()) ml"
        }
    }
}

extension NutrientUnit {
    var symbol: String { rawValue }
}

extension Nutrient {
    /// An amount in this nutrient's unit, such as "12.5 g". Energy uses
    /// `EnergyUnit.format(kilocalories:)` instead.
    func format(_ amount: Double) -> String {
        "\(amount.formatted(.number.precision(.fractionLength(0...1)))) \(unit.symbol)"
    }
}
