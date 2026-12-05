import Testing
@testable import HealthCore

struct RecipeRatingTests {
    @Test func onlyWholeStarsFromOneToFiveAreRatings() {
        #expect(RecipeRating.normalized(nil) == nil)
        #expect(RecipeRating.normalized(1) == 1)
        #expect(RecipeRating.normalized(5) == 5)
        // Out of range (a newer app or a damaged backup) reads as unrated.
        #expect(RecipeRating.normalized(0) == nil)
        #expect(RecipeRating.normalized(6) == nil)
        #expect(RecipeRating.normalized(-3) == nil)
    }

    @Test func tappingAStarSetsItAndTappingTheSameStarClearsIt() {
        #expect(RecipeRating.tapping(4, current: nil) == 4)
        #expect(RecipeRating.tapping(2, current: 4) == 2)
        #expect(RecipeRating.tapping(4, current: 4) == nil)
        // A star outside the range changes nothing.
        #expect(RecipeRating.tapping(7, current: 3) == 3)
    }

    @Test func voiceOverAdjustsOneStarAtATimeWithinTheRange() {
        #expect(RecipeRating.incremented(nil) == 1)
        #expect(RecipeRating.incremented(3) == 4)
        #expect(RecipeRating.incremented(5) == 5)
        #expect(RecipeRating.decremented(3) == 2)
        #expect(RecipeRating.decremented(1) == nil)
        #expect(RecipeRating.decremented(nil) == nil)
    }
}
