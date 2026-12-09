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
