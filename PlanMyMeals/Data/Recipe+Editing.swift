import Foundation
import SwiftData

extension Recipe {
    /// The recipe in the library's JSON format.
    var seed: RecipeSeed {
        RecipeSeed(
            key: key,
            name: name,
            category: category,
            mealTypes: mealTypes,
            servings: servings,
            prepMinutes: prepMinutes,
            packable: isPackable,
            fridgeDays: fridgeDays,
            freezable: isFreezable,
            ingredients: sortedIngredients.compactMap { ingredient in
                guard let food = ingredient.food, let quantity = ingredient.quantity else { return nil }
                return RecipeSeed.Ingredient(
                    food: food.key,
                    amount: quantity.unit == .toTaste ? nil : quantity.amount,
                    unit: quantity.unit
                )
            },
            steps: steps
        )
    }

    /// A draft to edit this recipe or, for a copy, to start a new one from it.
    func draft(asCopy: Bool) -> RecipeDraft {
        var draft = RecipeDraft(seed)
        if asCopy {
            draft.name = "\(name) (cópia)"
        }
        return draft
    }

    /// Saves `draft` as one of my recipes: into `recipe` when given, or else as a new recipe. Returns it.
    @discardableResult
    static func save(_ draft: RecipeDraft, into recipe: Recipe?, context: ModelContext) throws -> Recipe {
        let target: Recipe
        if let recipe {
            target = recipe
        } else {
            target = Recipe(key: "minha-\(UUID().uuidString.lowercased())", name: draft.name, servings: draft.servings)
            context.insert(target)
        }
        var foods: [String: Food] = [:]
        for food in try context.fetch(FetchDescriptor<Food>()) where foods[food.key] == nil {
            foods[food.key] = food
        }
        target.update(from: draft.seed(key: target.key), foods: foods, context: context, isLibrary: false)
        try context.save()
        return target
    }
}
