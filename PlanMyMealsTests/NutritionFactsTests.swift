import Testing
@testable import PlanMyMeals

struct NutritionFactsTests {
    @Test func scalingMultipliesEveryValue() {
        let facts = NutritionFacts(energyKcal: 200, protein: 10, carbohydrates: 30, fat: 4, fiber: 2)

        #expect(facts.scaled(by: 1.5) == NutritionFacts(energyKcal: 300, protein: 15, carbohydrates: 45, fat: 6, fiber: 3))
    }

    @Test func additionSumsEveryValue() {
        let rice = NutritionFacts(energyKcal: 350, protein: 7, carbohydrates: 78, fat: 1, fiber: 1)
        let chicken = NutritionFacts(energyKcal: 110, protein: 23, fat: 2)

        #expect(rice + chicken == NutritionFacts(energyKcal: 460, protein: 30, carbohydrates: 78, fat: 3, fiber: 1))
    }

    @Test func zeroChangesNothingWhenAdded() {
        let eggs = NutritionFacts(energyKcal: 150, protein: 12.5, fat: 11)

        #expect(eggs + .zero == eggs)
    }
}
