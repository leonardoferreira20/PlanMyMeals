import Testing
@testable import PlanMyMeals

struct DayTargetsTests {
    private let day = NutritionTargets(energyKcal: 2000, protein: 150)

    private func isClose(_ target: MealTarget?, to expected: MealTarget) -> Bool {
        guard let target else { return false }
        return abs(target.energyKcal - expected.energyKcal) < 0.001 && abs(target.protein - expected.protein) < 0.001
    }

    @Test func withEveryMealAtHomeTheDayFollowsTheDistribution() {
        let statuses: [MealType: SlotStatus] = [.breakfast: .home, .lunch: .packed, .snack: .packed, .dinner: .home]

        let meals = DayTargets.forMealsCookedAtHome(statuses: statuses, targets: day, distribution: .standard, eatingOut: [:])

        #expect(isClose(meals[.breakfast], to: MealTarget(energyKcal: 500, protein: 37.5)))
        #expect(isClose(meals[.lunch], to: MealTarget(energyKcal: 700, protein: 52.5)))
        #expect(isClose(meals[.snack], to: MealTarget(energyKcal: 200, protein: 15)))
        #expect(isClose(meals[.dinner], to: MealTarget(energyKcal: 600, protein: 45)))
    }

    @Test func aMealEatenOutAsItsShareLeavesTheOthersAsTheyWere() {
        let lunchOut = MealDistribution.standard.eatingOutEstimate(for: .lunch, of: day)
        let statuses: [MealType: SlotStatus] = [.breakfast: .home, .lunch: .eatingOut, .snack: .packed, .dinner: .home]

        let meals = DayTargets.forMealsCookedAtHome(statuses: statuses, targets: day, distribution: .standard, eatingOut: [.lunch: lunchOut])

        #expect(meals[.lunch] == nil)
        #expect(isClose(meals[.breakfast], to: MealTarget(energyKcal: 500, protein: 37.5)))
        #expect(isClose(meals[.dinner], to: MealTarget(energyKcal: 600, protein: 45)))
    }

    @Test func eatingOutMoreLeavesLessForHome() {
        let distribution = MealDistribution(percentages: [.breakfast: 25, .lunch: 50, .dinner: 25])
        let statuses: [MealType: SlotStatus] = [.breakfast: .home, .lunch: .eatingOut, .dinner: .home]

        let meals = DayTargets.forMealsCookedAtHome(
            statuses: statuses,
            targets: day,
            distribution: distribution,
            eatingOut: [.lunch: MealTarget(energyKcal: 1000, protein: 50)]
        )

        // 1000 kcal and 100 g are left for breakfast and dinner, at 25 % each.
        #expect(isClose(meals[.breakfast], to: MealTarget(energyKcal: 500, protein: 50)))
        #expect(isClose(meals[.dinner], to: MealTarget(energyKcal: 500, protein: 50)))
    }

    @Test func skippedMealsLeaveTheirShareToTheOthers() {
        let distribution = MealDistribution(percentages: [.breakfast: 20, .lunch: 40, .snack: 20, .dinner: 20])
        let statuses: [MealType: SlotStatus] = [.breakfast: .home, .lunch: .packed, .snack: .skipped, .dinner: .home]

        let meals = DayTargets.forMealsCookedAtHome(statuses: statuses, targets: day, distribution: distribution, eatingOut: [:])

        #expect(meals[.snack] == nil)
        #expect(isClose(meals[.breakfast], to: MealTarget(energyKcal: 500, protein: 37.5)))
        #expect(isClose(meals[.lunch], to: MealTarget(energyKcal: 1000, protein: 75)))
    }

    @Test func eatingOutBeyondTheTargetsLeavesNothingForHome() {
        let meals = DayTargets.forMealsCookedAtHome(
            statuses: [.lunch: .eatingOut, .dinner: .home],
            targets: day,
            distribution: .standard,
            eatingOut: [.lunch: MealTarget(energyKcal: 2500, protein: 200)]
        )

        #expect(meals[.dinner] == MealTarget(energyKcal: 0, protein: 0))
    }

    @Test func aDayWithoutHomeMealsHasNothingToPlan() {
        let meals = DayTargets.forMealsCookedAtHome(
            statuses: [.lunch: .eatingOut, .dinner: .skipped],
            targets: day,
            distribution: .standard,
            eatingOut: [:]
        )

        #expect(meals.isEmpty)
    }
}
