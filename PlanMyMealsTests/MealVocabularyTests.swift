import Testing
@testable import PlanMyMeals

struct MealVocabularyTests {
    @Test func mealsFollowTheOrderOfTheDay() {
        #expect(MealType.allCases.map(\.displayName) == ["Pequeno-almoço", "Almoço", "Lanche", "Jantar", "Ceia"])
    }

    @Test func onlyHomeAndPackedMealsAreCookedAtHome() {
        #expect(SlotStatus.home.isCookedAtHome)
        #expect(SlotStatus.packed.isCookedAtHome)
        #expect(!SlotStatus.eatingOut.isCookedAtHome)
        #expect(!SlotStatus.skipped.isCookedAtHome)
    }
}
