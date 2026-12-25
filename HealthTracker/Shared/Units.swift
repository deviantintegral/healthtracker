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
    /// What an unfinished first welcome wrote (`SetupHold.Records` as JSON).
    /// Device-local, like `onboarding`.
    static let welcomeRecords = "welcomeRecords"
    /// The last iCloud upload, download and problem (`ICloudSyncRecord` as
    /// JSON). About this device only: never mirrored to iCloud and never in
    /// a backup.
    static let iCloudSync = "iCloudSync"

    /// UI tests start from the locale defaults, with every reminder off.
    static func resetForUITesting() {
        UserDefaults.standard.removeObject(forKey: bodyWeightUnit)
        UserDefaults.standard.removeObject(forKey: energyUnit)
        UserDefaults.standard.removeObject(forKey: reminderSettings)
        UserDefaults.standard.removeObject(forKey: onboarding)
        UserDefaults.standard.removeObject(forKey: welcomeRecords)
    }
}

extension EntryAmount {
    /// How an amount reads in lists: "1 slice · 35 g" for one of "1 slice
    /// (35 g)", "2 slices · 70 g" for two, "60 g" or "250 ml"
    /// (HealthCore's `PortionText.servings`, as Siri says it). Without the
    /// food's sizes, the weight is only the one the size's name states.
    var displayText: String { displayText(basis: nil, sizes: []) }

    /// The same, with the weight or volume of the size from the label it
    /// was logged against ("2 slices · 70 g" for two of a 35 g "1 slice").
    /// VoiceOver labels pass ", " as the separator, as Siri does.
    func displayText(basis: LabelBasis?, sizes: [ServingSize], separator: String = " · ") -> String {
        switch self {
        case .servings(let count, let name):
            let all = basis.map { ServingScaler.allServings(basis: $0, servings: sizes) } ?? sizes
            return PortionText.servings(count, of: name, size: all.first { $0.name == name }, separator: separator)
        case .grams(let grams):
            return "\(grams.formatted()) g"
        case .milliliters(let ml):
            return "\(ml.formatted()) ml"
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
