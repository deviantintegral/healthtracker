import Foundation
import Testing
@testable import HealthCore

@Suite("Calorie goal source")
struct CalorieGoalSourceTests {
    @Test func storedValueRoundTripsAndUnknownReadsAsEntered() {
        // Entered stores nothing, so goals from before sources were recorded read the same.
        #expect(CalorieGoalSource.entered.storedValue == nil)
        #expect(CalorieGoalSource.weightGoal.storedValue == "weightGoal")
        for source in CalorieGoalSource.allCases {
            #expect(CalorieGoalSource(storedValue: source.storedValue) == source)
        }
        #expect(CalorieGoalSource(storedValue: nil) == .entered)
        #expect(CalorieGoalSource(storedValue: "") == .entered)
        #expect(CalorieGoalSource(storedValue: "somethingNewer") == .entered)
    }

    @Test func theBackupCarriesTheSourceAndOlderFilesHaveNone() throws {
        let day = Date(timeIntervalSince1970: 1_800_000_000)
        let backup = HealthBackup(calorieGoals: [
            .init(effectiveFrom: day, timeZone: "America/Toronto", kilocalories: 1820, createdAt: day, source: "weightGoal"),
            .init(effectiveFrom: day.addingTimeInterval(86_400), timeZone: "America/Toronto", kilocalories: 2000, createdAt: day),
        ])
        let decoded = try HealthBackupCodec.decode(HealthBackupCodec.encode(backup)).backup
        #expect(decoded.calorieGoals.map(\.source) == ["weightGoal", nil])

        // A file from before the field, and one with a value of the wrong type.
        let old = Data(#"""
        {"format": "healthtracker-backup", "formatVersion": 2, "foods": [], "meals": [], "weights": [], "dailyActivity": [],
         "calorieGoals": [{"effectiveFrom": "2026-11-01T04:00:00Z", "kilocalories": 2100},
                          {"effectiveFrom": "2026-11-02T04:00:00Z", "kilocalories": 2000, "source": 7}]}
        """#.utf8)
        let goals = try HealthBackupCodec.decode(old).backup.calorieGoals
        #expect(goals.map(\.kilocalories) == [2100, 2000])
        #expect(goals.map(\.source) == [nil, nil])
        #expect(goals.map { CalorieGoalSource(storedValue: $0.source) } == [.entered, .entered])
    }
}
