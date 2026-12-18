import Foundation

/// A weight goal as the planner sees it. Plain values, so HealthStore maps its model to this.
public struct WeightGoalRecord: Equatable, Sendable {
    /// The weight to reach, in kg.
    public var goalKilograms: Double
    /// The trend weight when the goal was set or last changed, in kg. The goal's
    /// direction (losing or gaining) comes from this, so passing the goal never flips it.
    public var startKilograms: Double
    /// The day to reach the goal by, if the user set one.
    public var targetDay: LoggedDay?

    public init(goalKilograms: Double, startKilograms: Double, targetDay: LoggedDay? = nil) {
        self.goalKilograms = goalKilograms
        self.startKilograms = startKilograms
        self.targetDay = targetDay
    }
}

/// How a daily calorie goal was set, so screens can say when it came from
/// the weight goal (issue #309). Stored on the goal, never guessed from its
/// value: the recommendation changes from day to day.
public enum CalorieGoalSource: String, Equatable, Sendable, CaseIterable {
    /// Typed into the Daily Goal field. Also every goal from before sources
    /// were recorded, and any value this version doesn't know.
    case entered
    /// Set with Use This Goal from the weight goal's recommendation (or its
    /// maintenance suggestion once the goal is reached).
    case weightGoal

    /// Reads the stored value: nil or unknown is `.entered`.
    public init(storedValue: String?) {
        self = storedValue.flatMap(Self.init(rawValue:)) ?? .entered
    }

    /// What to store: nil for `.entered`, so old and new records agree.
    public var storedValue: String? {
        self == .entered ? nil : rawValue
    }
}

/// Biological sex as Mifflin-St Jeor and the calorie floor use it.
public enum BodySex: String, Equatable, Sendable, CaseIterable {
    case female
    case male
    case notSet
}

/// What a maintenance estimate needs to know about a person. Every field is optional.
public struct BodyProfile: Equatable, Sendable {
    public var birthDate: Date?
    public var sex: BodySex
    public var heightCentimetres: Double?

    public init(birthDate: Date? = nil, sex: BodySex = .notSet, heightCentimetres: Double? = nil) {
        self.birthDate = birthDate
        self.sex = sex
        self.heightCentimetres = heightCentimetres
    }
}
