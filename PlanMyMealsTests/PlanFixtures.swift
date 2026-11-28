import Foundation
@testable import PlanMyMeals

/// The bundled recipe library as the planner sees it, and weeks to plan with it.
enum PlanFixtures {
    struct MissingResource: Error {
        let name: String
    }

    static func libraryRecipes() throws -> [PlanRecipe] {
        let foods = try FoodSeedFile.decode(from: data(named: "foods")).foods
        let foodsByKey = Dictionary(foods.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
        return try RecipeSeedFile.decode(from: data(named: "recipes")).recipes.compactMap { seed in
            let ingredients = seed.ingredients.map { ingredient in
                let food = foodsByKey[ingredient.food]
                let input = IngredientInput(
                    nutritionPer100g: food?.nutritionPer100g,
                    conversion: FoodConversion(gramsPerPiece: food?.gramsPerPiece, gramsPerMilliliter: food?.gramsPerMilliliter),
                    quantity: ingredient.quantity
                )
                return (foodKey: ingredient.food, input: input)
            }
            guard let perServing = NutritionCalculator.nutritionPerServing(of: ingredients.map(\.input), servings: seed.servings) else {
                return nil
            }
            return PlanRecipe(
                key: seed.key,
                category: seed.category,
                mealTypes: Set(seed.mealTypes),
                perServing: perServing,
                servings: seed.servings,
                prepMinutes: seed.prepMinutes,
                isPackable: seed.packable,
                fridgeDays: seed.fridgeDays,
                foodKeys: Set(seed.ingredients.filter { $0.unit != .toTaste }.map(\.food)),
                proteinSource: PlanRecipe.proteinSource(of: ingredients)
            )
        }
    }

    /// The week of `pattern`, with only the meals that have a share in `distribution`.
    static func week(_ pattern: WeekPattern = .standard, distribution: MealDistribution = .standard) -> [PlanDay] {
        Weekday.allCases.map { day in
            PlanDay(day: day, statuses: pattern.statuses(on: day).filter { distribution.activeMeals.contains($0.key) })
        }
    }

    private static func data(named name: String) throws -> Data {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
            throw MissingResource(name: name)
        }
        return try Data(contentsOf: url)
    }
}
