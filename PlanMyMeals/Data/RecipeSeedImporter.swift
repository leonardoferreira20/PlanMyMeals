import Foundation
import SwiftData

/// Keeps the recipes of the bundled library in the store.
///
/// Like `FoodSeedImporter`, every launch inserts the new recipes and refreshes the stored ones with the
/// same key, writing only what changed. Library recipes aren't edited in the app (they're duplicated
/// instead), so a refresh never loses changes. Library recipes that left the library are deleted; my own
/// recipes are left alone.
/// Ingredients are linked to the stored foods by key, so foods must be imported first.
enum RecipeSeedImporter {
    enum ImportError: Error, Equatable {
        case missingSeedFile
        /// Keys of foods that the recipes use but the store doesn't have. Nothing was imported.
        case unknownFoods([String])
    }

    static func importBundledRecipes(into context: ModelContext, bundle: Bundle = .main) throws {
        guard let url = bundle.url(forResource: "recipes", withExtension: "json") else {
            throw ImportError.missingSeedFile
        }
        try importRecipes(from: RecipeSeedFile.decode(from: Data(contentsOf: url)), into: context)
    }

    /// Returns whether anything changed (and was saved).
    @discardableResult
    static func importRecipes(from file: RecipeSeedFile, into context: ModelContext) throws -> Bool {
        var foods: [String: Food] = [:]
        for food in try context.fetch(FetchDescriptor<Food>()) where foods[food.key] == nil {
            foods[food.key] = food
        }
        let unknownFoods = Set(file.recipes.flatMap { $0.ingredients.map(\.food) }).subtracting(foods.keys)
        guard unknownFoods.isEmpty else {
            throw ImportError.unknownFoods(unknownFoods.sorted())
        }

        let seedKeys = Set(file.recipes.map(\.key))
        var storedRecipes: [String: Recipe] = [:]
        for recipe in try context.fetch(FetchDescriptor<Recipe>()) {
            if recipe.isLibrary, !seedKeys.contains(recipe.key) {
                context.delete(recipe)
            } else if storedRecipes[recipe.key] == nil {
                storedRecipes[recipe.key] = recipe
            }
        }
        for seed in file.recipes {
            let recipe: Recipe
            if let stored = storedRecipes[seed.key] {
                recipe = stored
            } else {
                recipe = Recipe(key: seed.key, name: seed.name, servings: seed.servings)
                context.insert(recipe)
                storedRecipes[seed.key] = recipe
            }
            recipe.update(from: seed, foods: foods, context: context)
        }
        guard context.hasChanges else { return false }
        try context.save()
        return true
    }
}

extension Recipe {
    /// Copies the seed values, touching only what differs so unchanged recipes aren't saved again. Used for
    /// the library and for my own recipes, which are saved through the same format. Ingredients whose food
    /// isn't in `foods` are left out.
    func update(from seed: RecipeSeed, foods: [String: Food], context: ModelContext, isLibrary: Bool = true) {
        setIfChanged(\.name, seed.name)
        setIfChanged(\.categoryValue, seed.category.rawValue)
        setIfChanged(\.isLibrary, isLibrary)
        setIfChanged(\.servings, seed.servings)
        setIfChanged(\.prepMinutes, seed.prepMinutes)
        setIfChanged(\.mealTypeValues, seed.mealTypes.map(\.rawValue))
        setIfChanged(\.isPackable, seed.packable)
        setIfChanged(\.fridgeDays, seed.fridgeDays)
        setIfChanged(\.isFreezable, seed.freezable)
        setIfChanged(\.steps, seed.steps)

        let storedLines = sortedIngredients.map { IngredientLine(food: $0.food?.key, quantity: $0.quantity) }
        let seedLines = seed.ingredients.map { IngredientLine(food: $0.food, quantity: $0.quantity) }
        guard storedLines != seedLines else { return }
        for ingredient in ingredients ?? [] {
            context.delete(ingredient)
        }
        var newIngredients: [RecipeIngredient] = []
        for (position, line) in seed.ingredients.enumerated() {
            guard let food = foods[line.food] else { continue }
            let ingredient = RecipeIngredient(food: food, quantity: line.quantity, position: position)
            context.insert(ingredient)
            newIngredients.append(ingredient)
        }
        ingredients = newIngredients
    }
}

/// An ingredient line as the importer compares them.
private struct IngredientLine: Equatable {
    var food: String?
    var quantity: Quantity?
}
