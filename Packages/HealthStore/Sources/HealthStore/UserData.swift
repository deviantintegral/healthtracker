import Foundation
import HealthCore
import SwiftData

/// Whether the app is already set up with the user's data, which a new device
/// gets from iCloud.
public enum UserData {
    /// Whether there is any profile, weight goal, daily goal, nutrient goal,
    /// weigh-in or logged food. Saved foods and recipes alone don't count,
    /// nor do the records in `ownRecords`, which the welcome wrote on this
    /// device. With `countingHealthWeights` off, neither do weights from
    /// Apple Health, which this device may have imported itself.
    public static func exists(
        in context: ModelContext, besides ownRecords: SetupHold.Records = SetupHold.Records(),
        countingHealthWeights: Bool = true
    ) throws -> Bool {
        let created = ownRecords.createdAt
        if try context.fetch(FetchDescriptor<UserProfile>()).contains(where: { !created.contains($0.createdAt) }) { return true }
        if try context.fetch(FetchDescriptor<WeightGoal>()).contains(where: { !created.contains($0.createdAt) }) { return true }
        if try context.fetch(FetchDescriptor<CalorieGoal>()).contains(where: { !created.contains($0.createdAt) }) { return true }
        if try context.fetch(FetchDescriptor<NutrientGoal>()).contains(where: { !created.contains($0.createdAt) }) { return true }
        if try count(FoodEntry.self, in: context) > 0 { return true }

        let app = WeightEntry.Origin.app.rawValue
        var weights = countingHealthWeights
            ? FetchDescriptor<WeightEntry>()
            : FetchDescriptor<WeightEntry>(predicate: #Predicate { $0.originRaw == app })
        // One more than the welcome's own is enough to tell.
        weights.fetchLimit = ownRecords.weights.count + 1
        return try context.fetch(weights).contains { !ownRecords.weights.contains($0.syncID) }
    }

    /// Inserts a profile and a weight goal beside any already there, as an
    /// import from iCloud does. For the scripted iCloud of UI tests and for
    /// unit tests: the user's edits go through `UserProfile.update` and
    /// `WeightGoal.set`.
    public static func insertAsImported(
        _ body: BodyProfile, goalKilograms: Double, savedAt date: Date, in context: ModelContext
    ) {
        let profile = UserProfile()
        profile.birthDate = body.birthDate
        profile.sex = body.sex
        profile.heightCentimetres = body.heightCentimetres
        profile.createdAt = date
        profile.updatedAt = date
        context.insert(profile)
        let goal = WeightGoal(goalKilograms: goalKilograms, startKilograms: nil, targetDay: nil, timeZone: .current)
        goal.createdAt = date
        goal.updatedAt = date
        context.insert(goal)
    }

    /// A model's record type in iCloud: Core Data puts `CD_` before its name.
    static func iCloudType(_ model: any PersistentModel.Type) -> String {
        "CD_\(Schema.entityName(for: model))"
    }

    /// How many records of each synced type the store holds, by the type's
    /// name in iCloud.
    public static func countsByICloudType(in context: ModelContext) throws -> [String: Int] {
        var counts: [String: Int] = [:]
        for model in SchemaV18.mainStoreModels {
            counts[iCloudType(model)] = try count(model, in: context)
        }
        return counts
    }

    private static func count<Model: PersistentModel>(
        _ model: Model.Type, in context: ModelContext
    ) throws -> Int {
        try context.fetchCount(FetchDescriptor<Model>())
    }
}
