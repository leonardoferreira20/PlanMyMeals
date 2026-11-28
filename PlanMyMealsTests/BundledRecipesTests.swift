import Foundation
import Testing
@testable import PlanMyMeals

/// Checks the recipe library shipped with the app (`Resources/Seed/recipes.json`) against the food base.
struct BundledRecipesTests {
    private let recipes: [RecipeSeed]
    private let foods: [String: FoodSeed]

    init() throws {
        let recipesURL = try #require(Bundle.main.url(forResource: "recipes", withExtension: "json"))
        recipes = try RecipeSeedFile.decode(from: Data(contentsOf: recipesURL)).recipes
        let foodsURL = try #require(Bundle.main.url(forResource: "foods", withExtension: "json"))
        let foodList = try FoodSeedFile.decode(from: Data(contentsOf: foodsURL)).foods
        foods = Dictionary(foodList.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
    }

    @Test func keysAreUniqueAndReadable() {
        let keys = recipes.map(\.key)

        #expect(Set(keys).count == keys.count)
        for key in keys {
            #expect(key.wholeMatch(of: /[a-z0-9]+(-[a-z0-9]+)*/) != nil, "\(key)")
        }
    }

    @Test func everyRecipeIsComplete() {
        for recipe in recipes {
            #expect(!recipe.name.isEmpty, "\(recipe.key)")
            #expect(recipe.servings > 0, "\(recipe.key)")
            #expect(!recipe.mealTypes.isEmpty, "\(recipe.key)")
            #expect(!recipe.ingredients.isEmpty, "\(recipe.key)")
            #expect(!recipe.steps.isEmpty, "\(recipe.key)")
            #expect(recipe.fridgeDays >= 0, "\(recipe.key)")
        }
    }

    @Test func everyIngredientIsInTheFoodBase() {
        for recipe in recipes {
            for ingredient in recipe.ingredients {
                #expect(foods[ingredient.food] != nil, "\(recipe.key): \(ingredient.food)")
            }
        }
    }

    @Test func amountsAreGivenExceptForToTaste() {
        for recipe in recipes {
            for ingredient in recipe.ingredients {
                if ingredient.unit == .toTaste {
                    #expect(ingredient.amount == nil, "\(recipe.key): \(ingredient.food)")
                } else {
                    #expect((ingredient.amount ?? 0) > 0, "\(recipe.key): \(ingredient.food)")
                }
            }
        }
    }

    @Test func everyRecipeHasNutrition() {
        for recipe in recipes {
            let inputs = recipe.ingredients.map { ingredient in
                let food = foods[ingredient.food]
                return IngredientInput(
                    nutritionPer100g: food?.nutritionPer100g,
                    conversion: FoodConversion(gramsPerPiece: food?.gramsPerPiece, gramsPerMilliliter: food?.gramsPerMilliliter),
                    quantity: ingredient.quantity
                )
            }
            #expect(NutritionCalculator.nutritionPerServing(of: inputs, servings: recipe.servings) != nil, "\(recipe.key)")
        }
    }

    /// Dishes take 30 minutes at most; soups are cooked in batches and may take longer.
    @Test func dishesAreQuick() {
        for recipe in recipes where recipe.category != .soup {
            #expect(recipe.prepMinutes <= 30, "\(recipe.key)")
        }
    }

    @Test func soupsAreStartersOfLunchAndDinner() {
        for recipe in recipes where recipe.category == .soup {
            #expect(Set(recipe.mealTypes) == [.lunch, .dinner], "\(recipe.key)")
        }
    }

    /// Foods that are only welcome in some recipes (docs/receitas-iniciais.md).
    @Test(arguments: [
        ("queijo-flamengo", ["tosta-mista", "croissant-misto"]),
        ("tomate-pelado", ["almondegas-peru-esparguete", "esparguete-bolonhesa", "chili-com-carne"]),
        ("concentrado-tomate", ["almondegas-peru-esparguete", "esparguete-bolonhesa", "chili-com-carne"]),
    ])
    func restrictedFoodsOnlyWhereApproved(food: String, approvedRecipes: [String]) {
        let recipesWithFood = recipes.filter { $0.ingredients.contains { $0.food == food } }.map(\.key)

        #expect(Set(recipesWithFood).isSubset(of: approvedRecipes), "\(food)")
    }

    /// Foods I don't eat (docs/receitas-iniciais.md) that are in the food base, so they stay out of every recipe.
    @Test(arguments: ["abacate", "pepino", "curgete"])
    func dislikedFoodsAreNeverUsed(food: String) {
        #expect(recipes.allSatisfy { recipe in !recipe.ingredients.contains { $0.food == food } })
    }
}
