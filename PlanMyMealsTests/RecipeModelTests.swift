import SwiftData
import Testing
@testable import PlanMyMeals

@MainActor
struct RecipeModelTests {
    private let container: ModelContainer

    init() throws {
        container = try ModelContainer(
            for: Food.self, Recipe.self, RecipeIngredient.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    @Test func nutritionPerServingComesFromTheIngredients() {
        let chicken = Food(key: "peito-frango-cru", name: "Peito de frango", nutritionPer100g: NutritionFacts(energyKcal: 110, protein: 23))
        let eggs = Food(
            key: "ovo-cru",
            name: "Ovo",
            nutritionPer100g: NutritionFacts(energyKcal: 150, protein: 12.5),
            conversion: FoodConversion(gramsPerPiece: 50)
        )
        let recipe = Recipe(key: "frango-com-ovo", name: "Frango com ovo", servings: 2, mealTypes: [.lunch, .dinner])
        container.mainContext.insert(recipe)

        recipe.ingredients = [
            RecipeIngredient(food: chicken, quantity: Quantity(amount: 300, unit: .gram), position: 0),
            RecipeIngredient(food: eggs, quantity: Quantity(amount: 2, unit: .piece), position: 1),
        ]

        // 300 g of chicken (330 kcal, 69 g) + 2 eggs of 50 g (150 kcal, 12.5 g), split in two.
        #expect(recipe.nutritionPerServing == NutritionFacts(energyKcal: 240, protein: 40.75))
        #expect(recipe.mealTypes == [.lunch, .dinner])
        #expect(recipe.sortedIngredients.map { $0.food?.name } == ["Peito de frango", "Ovo"])
    }

    @Test func ingredientWithoutFoodLeavesTheRecipeWithoutNutrition() {
        let recipe = Recipe(key: "incompleta", name: "Receita incompleta", servings: 1)
        container.mainContext.insert(recipe)
        let ingredient = RecipeIngredient(
            food: Food(key: "arroz-cru", name: "Arroz", nutritionPer100g: NutritionFacts(energyKcal: 360, protein: 8)),
            quantity: Quantity(amount: 100, unit: .gram),
            position: 0
        )
        recipe.ingredients = [ingredient]

        ingredient.food = nil

        #expect(recipe.nutritionPerServing == nil)
    }

    @Test func foodWithoutNutritionDataLeavesTheRecipeWithoutNutrition() {
        let recipe = Recipe(key: "torrada-salmao-fumado", name: "Torrada com salmão fumado", servings: 1)
        container.mainContext.insert(recipe)

        recipe.ingredients = [
            RecipeIngredient(
                food: Food(key: "salmao-fumado", name: "Salmão fumado", nutritionPer100g: nil),
                quantity: Quantity(amount: 50, unit: .gram),
                position: 0
            ),
        ]

        #expect(recipe.nutritionPerServing == nil)
    }
}
