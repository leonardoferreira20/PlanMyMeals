import Testing
@testable import PlanMyMeals

struct MealDistributionTests {
    private let day = NutritionTargets(energyKcal: 2000, protein: 150)

    @Test func theStandardDistributionSharesTheWholeDay() {
        let meals = MealDistribution.standard.split(day)

        #expect(MealDistribution.standard.total == 100)
        #expect(meals[.breakfast] == MealTarget(energyKcal: 500, protein: 37.5))
        #expect(meals[.lunch] == MealTarget(energyKcal: 700, protein: 52.5))
        #expect(meals[.snack] == MealTarget(energyKcal: 200, protein: 15))
        #expect(meals[.dinner] == MealTarget(energyKcal: 600, protein: 45))
        #expect(meals[.supper] == MealTarget(energyKcal: 0, protein: 0))
    }

    @Test func onlyTheGivenMealsShareTheDay() {
        let distribution = MealDistribution(percentages: [.breakfast: 40, .lunch: 30, .dinner: 30])

        let meals = distribution.split(day, among: [.lunch, .dinner])

        #expect(meals.count == 2)
        #expect(meals[.lunch] == MealTarget(energyKcal: 1000, protein: 75))
        #expect(meals[.dinner] == MealTarget(energyKcal: 1000, protein: 75))
    }

    @Test func percentagesWorkInProportionWhenTheyDontAddUpTo100() throws {
        let distribution = MealDistribution(percentages: [.breakfast: 50, .lunch: 50, .dinner: 50, .snack: 0, .supper: 0])

        let lunch = try #require(distribution.split(day)[.lunch])

        #expect(distribution.total == 150)
        #expect(abs(lunch.energyKcal - 2000.0 / 3) < 0.001)
    }

    @Test func mealsAllAtZeroShareTheDayEqually() {
        let meals = MealDistribution.standard.split(day, among: [.supper])

        #expect(meals[.supper] == MealTarget(energyKcal: 2000, protein: 150))
    }

    @Test func missingMealsCountAsZero() {
        #expect(MealDistribution(percentages: [.lunch: 100]) == MealDistribution(percentages: [.lunch: 100, .supper: 0]))
    }

    @Test func onlyMealsWithAShareAreInUse() {
        #expect(MealDistribution.standard.activeMeals == [.breakfast, .lunch, .snack, .dinner])
    }

    @Test func aMealEatenOutCountsAsItsShareUnlessSetByHand() {
        let distribution = MealDistribution.standard

        #expect(distribution.eatingOutEstimate(for: .lunch, of: day) == MealTarget(energyKcal: 700, protein: 52.5))
        #expect(distribution.eatingOutEstimate(for: .lunch, of: day, energyKcal: 900) == MealTarget(energyKcal: 900, protein: 52.5))
    }
}
