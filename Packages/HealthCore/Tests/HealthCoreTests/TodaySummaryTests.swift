import Testing
import HealthCore

/// Today's Calories Remaining or Over figure.
struct RemainingCaloriesDisplayTests {
    @Test func remainingOrOverTheGoal() {
        #expect(RemainingCalories.compute(goal: nil, eaten: 500, active: 300).display == .noGoal)
        #expect(RemainingCalories.compute(goal: 2000, eaten: 1500, active: 350).display == .remaining(850))
        // Exactly at the goal still reads as remaining.
        #expect(RemainingCalories.compute(goal: 2000, eaten: 2000, active: nil).display == .remaining(0))
        #expect(RemainingCalories.compute(goal: 2000, eaten: 2600, active: 350).display == .over(250))
        // Under half a kilocalorie over shows as 0 remaining, never "0 over".
        #expect(RemainingCalories.compute(goal: 2000, eaten: 2000.4, active: nil).display == .remaining(0))
    }
}
