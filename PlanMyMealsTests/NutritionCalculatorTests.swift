import Testing
@testable import PlanMyMeals

struct NutritionCalculatorTests {
    private let chickenPer100g = NutritionFacts(energyKcal: 110, protein: 23)
    private let ricePer100g = NutritionFacts(energyKcal: 360, protein: 8)

    private func ingredient(_ per100g: NutritionFacts, grams: Double) -> IngredientInput {
        IngredientInput(nutritionPer100g: per100g, conversion: FoodConversion(), quantity: Quantity(amount: grams, unit: .gram))
    }

    @Test func ingredientNutritionFollowsItsWeight() {
        let facts = NutritionCalculator.nutrition(of: ingredient(chickenPer100g, grams: 150))

        #expect(facts == NutritionFacts(energyKcal: 165, protein: 34.5))
    }

    @Test func recipeNutritionIsSplitByServings() {
        let ingredients = [ingredient(chickenPer100g, grams: 300), ingredient(ricePer100g, grams: 150)]

        let perServing = NutritionCalculator.nutritionPerServing(of: ingredients, servings: 2)

        // 330 + 540 kcal and 69 + 12 g of protein, split in two.
        #expect(perServing == NutritionFacts(energyKcal: 435, protein: 40.5))
    }

    @Test func toTasteIngredientsAddNothing() {
        let salt = IngredientInput(nutritionPer100g: .zero, conversion: FoodConversion(), quantity: Quantity(amount: 0, unit: .toTaste))

        let perServing = NutritionCalculator.nutritionPerServing(of: [ingredient(chickenPer100g, grams: 100), salt], servings: 1)

        #expect(perServing == chickenPer100g)
    }

    @Test func toTasteIngredientsNeedNoNutritionData() {
        let bayLeaf = IngredientInput(nutritionPer100g: nil, conversion: FoodConversion(), quantity: Quantity(amount: 0, unit: .toTaste))

        let perServing = NutritionCalculator.nutritionPerServing(of: [ingredient(chickenPer100g, grams: 100), bayLeaf], servings: 1)

        #expect(perServing == chickenPer100g)
    }

    @Test func ingredientWithoutNutritionDataGivesNoTotal() {
        let smokedSalmon = IngredientInput(nutritionPer100g: nil, conversion: FoodConversion(), quantity: Quantity(amount: 50, unit: .gram))

        let perServing = NutritionCalculator.nutritionPerServing(of: [ingredient(chickenPer100g, grams: 100), smokedSalmon], servings: 1)

        #expect(perServing == nil)
    }

    @Test func unconvertibleIngredientGivesNoTotal() {
        let eggsWithoutWeight = IngredientInput(
            nutritionPer100g: NutritionFacts(energyKcal: 150, protein: 12.5),
            conversion: FoodConversion(),
            quantity: Quantity(amount: 2, unit: .piece)
        )

        let perServing = NutritionCalculator.nutritionPerServing(of: [ingredient(chickenPer100g, grams: 100), eggsWithoutWeight], servings: 1)

        #expect(perServing == nil)
    }

    @Test(arguments: [0, -1])
    func recipeWithoutServingsGivesNoTotal(servings: Int) {
        #expect(NutritionCalculator.nutritionPerServing(of: [ingredient(chickenPer100g, grams: 100)], servings: servings) == nil)
    }
}
