import Testing
@testable import PlanMyMeals

struct WeekPatternTests {
    @Test func theProposalPacksLunchAndTheSnackOnWeekdays() {
        let pattern = WeekPattern.standard

        #expect(pattern.status(on: .monday, for: .lunch) == .packed)
        #expect(pattern.status(on: .friday, for: .snack) == .packed)
        #expect(pattern.status(on: .monday, for: .dinner) == .home)
        #expect(pattern.status(on: .saturday, for: .lunch) == .home)
    }

    @Test func changingAMealLeavesTheOthersAlone() {
        var pattern = WeekPattern.standard

        pattern.setStatus(.eatingOut, on: .tuesday, for: .lunch)

        #expect(pattern.status(on: .tuesday, for: .lunch) == .eatingOut)
        #expect(pattern.status(on: .wednesday, for: .lunch) == .packed)
        #expect(pattern.statuses(on: .tuesday)[.dinner] == .home)
    }

    @Test func rawValuesRoundTrip() {
        var pattern = WeekPattern.standard
        pattern.setStatus(.skipped, on: .sunday, for: .supper)

        #expect(pattern.rawValues.count == Weekday.allCases.count * MealType.allCases.count)
        #expect(WeekPattern(rawValues: pattern.rawValues) == pattern)
    }

    @Test func missingOrUnknownValuesTakeTheProposal() {
        #expect(WeekPattern(rawValues: []) == .standard)

        let pattern = WeekPattern(rawValues: ["eatingOut", "nonsense"])

        #expect(pattern.status(on: .monday, for: .breakfast) == .eatingOut)
        #expect(pattern.status(on: .monday, for: .lunch) == .packed)
    }
}
