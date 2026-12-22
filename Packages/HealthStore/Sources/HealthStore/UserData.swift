import SwiftData

/// Whether the app is already set up with the user's data, which a new device
/// gets from iCloud.
public enum UserData {
    /// Whether there is any profile, weight goal, daily goal, weigh-in or
    /// logged food. Saved foods and recipes alone don't count.
    public static func exists(in context: ModelContext) throws -> Bool {
        try any(UserProfile.self, in: context)
            || any(WeightGoal.self, in: context)
            || any(CalorieGoal.self, in: context)
            || any(WeightEntry.self, in: context)
            || any(FoodEntry.self, in: context)
    }

    private static func any<Model: PersistentModel>(
        _ model: Model.Type, in context: ModelContext
    ) throws -> Bool {
        var descriptor = FetchDescriptor<Model>()
        descriptor.fetchLimit = 1
        return try context.fetchCount(descriptor) > 0
    }
}
