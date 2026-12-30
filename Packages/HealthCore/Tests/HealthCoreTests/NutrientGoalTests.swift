import Foundation
import Testing
@testable import HealthCore

struct NutrientGoalSelectorTests {
    private let monday = LoggedDay(year: 2026, month: 12, day: 7)
    private var tuesday: LoggedDay { monday.adding(days: 1) }
    private var wednesday: LoggedDay { monday.adding(days: 2) }

    private func record(
        _ nutrient: Nutrient, _ amount: Double?, _ day: LoggedDay, updated: TimeInterval = 0, created: TimeInterval = 0
    ) -> NutrientGoalRecord {
        NutrientGoalRecord(
            nutrientRaw: nutrient.rawValue, amount: amount, effectiveFrom: day,
            createdAt: Date(timeIntervalSince1970: created), updatedAt: Date(timeIntervalSince1970: updated)
        )
    }

    @Test func goalAppliesFromItsDayUntilTheNextOrAClear() {
        let records = [
            record(.protein, 100, monday),
            record(.protein, nil, wednesday),
            record(.sodium, 2_300, tuesday),
        ]
        #expect(NutrientGoalSelector.goals(on: monday.adding(days: -1), in: records).isEmpty)
        #expect(NutrientGoalSelector.goals(on: monday, in: records).mapValues(\.amount) == [.protein: 100])
        #expect(NutrientGoalSelector.goals(on: tuesday, in: records).mapValues(\.amount) == [.protein: 100, .sodium: 2_300])
        // Cleared: the record still wins, but there's no goal.
        #expect(NutrientGoalSelector.goals(on: wednesday, in: records).mapValues(\.amount) == [.sodium: 2_300])
        #expect(NutrientGoalSelector.winner(nutrientRaw: "protein", on: wednesday, in: records) == record(.protein, nil, wednesday))
    }

    @Test func ignoresNutrientsWithNoKind() {
        let unknown = NutrientGoalRecord(
            nutrientRaw: "caffeine", amount: 200, effectiveFrom: monday, createdAt: .distantPast, updatedAt: .distantPast
        )
        let records = [unknown, record(.energy, 2_000, monday), record(.iron, 18, monday)]
        #expect(NutrientGoalSelector.goals(on: monday, in: records).isEmpty)
        #expect(NutrientGoalSelector.history(of: records).isEmpty)
        // Asked by raw value, it's still found: writes replace it.
        #expect(NutrientGoalSelector.winner(nutrientRaw: "caffeine", on: monday, in: records) == unknown)
    }

    @Test func recordsForOneDayResolveTheSameWayInAnyOrder() {
        // Each pair differs only in the next tie-break.
        let pairs = [
            (winner: record(.protein, 90, monday, updated: 2, created: 1), loser: record(.protein, 150, monday, updated: 1, created: 2)),
            (winner: record(.protein, 90, monday, updated: 1, created: 2), loser: record(.protein, 150, monday, updated: 1, created: 1)),
            (winner: record(.protein, 150, monday), loser: record(.protein, 90, monday)),
            (winner: record(.protein, 0, monday), loser: record(.protein, nil, monday)),
        ]
        for pair in pairs {
            for records in [[pair.winner, pair.loser], [pair.loser, pair.winner]] {
                #expect(NutrientGoalSelector.winner(nutrientRaw: "protein", on: monday, in: records) == pair.winner)
                #expect(NutrientGoalSelector.history(of: records) == [pair.winner])
            }
        }
    }

    @Test func historyIsNewestFirstAndOnlyShowsClearsThatClearSomething() {
        let thursday = monday.adding(days: 3)
        let records = [
            record(.sodium, nil, monday),  // nothing to clear
            record(.sodium, 2_300, tuesday),
            record(.protein, 100, tuesday),
            record(.protein, nil, wednesday),
            record(.protein, nil, thursday),  // already cleared
        ]
        #expect(NutrientGoalSelector.history(of: records) == [
            record(.protein, nil, wednesday),
            record(.protein, 100, tuesday),
            record(.sodium, 2_300, tuesday),
        ])
    }

    @Test func showsListedNutrientsAndGoalsInLabelOrder() {
        let total = DailyNutrition.total(of: [NutrientValues([.energy: 500, .protein: 30, .iron: 2])])
        #expect(NutrientGoalRule.shownNutrients(total: total, goals: [.protein, .sodium], hasEntries: true)
            == [.energy, .sodium, .protein, .iron])
        let nothing = DailyNutrition.total(of: [])
        #expect(NutrientGoalRule.shownNutrients(total: nothing, goals: [.protein, .sodium], hasEntries: false).isEmpty)
        // Something logged that lists no nutrients at all.
        #expect(NutrientGoalRule.shownNutrients(total: nothing, goals: [.sodium], hasEntries: true) == [.sodium])
    }
}

struct NutrientGoalProgressTests {
    private let canadian = Locale(identifier: "en_CA")

    private func protein(_ total: Double?, incomplete: Bool = false, goal: Double = 120) -> NutrientGoalProgress {
        NutrientGoalProgress(nutrient: .protein, kind: .target, goal: goal, total: total, isIncomplete: incomplete)
    }

    private func sodium(_ total: Double?, incomplete: Bool = false, goal: Double = 2_300) -> NutrientGoalProgress {
        NutrientGoalProgress(nutrient: .sodium, kind: .limit, goal: goal, total: total, isIncomplete: incomplete)
    }

    private func expect(
        _ progress: NutrientGoalProgress, _ state: NutrientGoalProgress.State, share: Double?,
        amount: String, line: String, spoken: String, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        #expect(progress.state == state, sourceLocation: sourceLocation)
        #expect(progress.share == share, sourceLocation: sourceLocation)
        #expect(NutrientGoalText.amount(progress, locale: canadian) == amount, sourceLocation: sourceLocation)
        #expect(NutrientGoalText.state(progress, locale: canadian) == line, sourceLocation: sourceLocation)
        #expect(NutrientGoalText.spoken(progress, locale: canadian) == spoken, sourceLocation: sourceLocation)
    }

    @Test func proteinTargetStates() {
        expect(
            protein(84), .underGoal(36), share: 0.7,
            amount: "84 g of 120 g", line: "36 g under goal",
            spoken: "Protein. 84 grams of 120 grams. 36 grams under goal."
        )
        expect(
            protein(126), .goalReached, share: 1,
            amount: "126 g of 120 g", line: "Goal Reached",
            spoken: "Protein. 126 grams of 120 grams. Goal reached."
        )
        // Already reached, whatever the unlisted foods hold.
        expect(
            protein(126, incomplete: true), .goalReached, share: 1,
            amount: "≥ 126 g of 120 g", line: "Goal Reached",
            spoken: "Protein. At least 126 grams of 120 grams. Goal reached."
        )
        expect(
            protein(84, incomplete: true), .unsettled, share: 0.7,
            amount: "≥ 84 g of 120 g", line: "May be higher: some foods don’t list it",
            spoken: "Protein. At least 84 grams of 120 grams. May be higher: some foods don’t list it."
        )
        expect(
            protein(nil, incomplete: true), .notListed, share: nil,
            amount: "Not listed", line: "Goal 120 g. None of the foods list it",
            spoken: "Protein. Not listed. Goal 120 grams. None of the foods list it."
        )
    }

    @Test func sodiumLimitStates() {
        expect(
            sodium(1_800), .underLimit(500), share: 1_800.0 / 2_300,
            amount: "1,800 mg of 2,300 mg", line: "500 mg under limit",
            spoken: "Sodium. 1,800 milligrams of 2,300 milligrams. 500 milligrams under limit."
        )
        expect(
            sodium(2_300), .atLimit, share: 1,
            amount: "2,300 mg of 2,300 mg", line: "At limit",
            spoken: "Sodium. 2,300 milligrams of 2,300 milligrams. At limit."
        )
        expect(
            sodium(2_600), .overLimit(300, atLeast: false), share: 1,
            amount: "2,600 mg of 2,300 mg", line: "300 mg over limit",
            spoken: "Sodium. 2,600 milligrams of 2,300 milligrams. 300 milligrams over limit."
        )
        expect(
            sodium(2_600, incomplete: true), .overLimit(300, atLeast: true), share: 1,
            amount: "≥ 2,600 mg of 2,300 mg", line: "At least 300 mg over limit",
            spoken: "Sodium. At least 2,600 milligrams of 2,300 milligrams. At least 300 milligrams over limit."
        )
        expect(
            sodium(nil), .notListed, share: nil,
            amount: "Not listed", line: "Limit 2,300 mg. None of the foods list it",
            spoken: "Sodium. Not listed. Limit 2,300 milligrams. None of the foods list it."
        )
    }

    @Test(arguments: [1_800.0, 2_300, 2_300.04])
    func incompleteTotalIsNeverUnderTheLimit(total: Double) {
        let progress = sodium(total, incomplete: true)
        #expect(progress.state == .unsettled)
        #expect(!progress.isSettled)
        for text in [NutrientGoalText.state(progress, locale: canadian), NutrientGoalText.spoken(progress, locale: canadian)] {
            #expect(!text.localizedCaseInsensitiveContains("under limit"))
            #expect(text.contains("May be higher"))
        }
    }

    @Test func comparesAmountsAsShown() {
        #expect(protein(119.96).state == .goalReached)
        #expect(protein(119.96).share == 1)
        #expect(sodium(2_300.04).state == .atLimit)
        #expect(sodium(2_300.06).state == .overLimit(0.1, atLeast: false))
        // The row's three numbers add up: 84.4 and 35.6 make 120.
        #expect(protein(84.36).state == .underGoal(35.6))
    }

    @Test func goalOfZeroIsFullOnceAnythingIsEaten() {
        #expect(sodium(0, goal: 0).state == .atLimit)
        #expect(sodium(0, goal: 0).share == 0)
        #expect(sodium(5, goal: 0).share == 1)
        #expect(sodium(5, goal: -1).share == 1)
    }

    @Test func wordsNumbersForTheLocaleAndOne() {
        let french = Locale(identifier: "fr_CA")
        #expect(Nutrient.sodium.format(2_300.5, locale: french) == "2\u{a0}300,5 mg")
        #expect(NutrientGoalText.amount(sodium(1_800.5), locale: french) == "1\u{a0}800,5 mg of 2\u{a0}300 mg")
        #expect(NutrientGoalText.spoken(protein(1, goal: 2), locale: canadian)
            == "Protein. 1 gram of 2 grams. 1 gram under goal.")
    }

    @Test func namesAndActionsFollowTheKind() {
        #expect(NutrientGoalRule.nutrients.map(NutrientGoalText.name) == ["Protein Goal", "Sodium Limit"])
        #expect(NutrientGoalText.setAction(.protein) == "Set Protein Goal")
        #expect(NutrientGoalText.clearAction(.sodium) == "Clear Sodium Limit")
        #expect(NutrientGoalText.clearedMessage(.protein) == "Cleared Protein Goal")
        #expect(NutrientGoalText.none(.protein) == "No goal")
        #expect(NutrientGoalText.none(.sodium) == "No limit")
    }
}
