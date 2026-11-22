import SwiftData

/// A recipe from the library. Its nutrition is always computed from the ingredients.
@Model
final class Recipe {
    /// Stable identifier used by the seed files, e.g. "frango-grelhado-arroz-brocolos".
    var key: String = ""
    var name: String = ""
    var servings: Int = 1
    var prepMinutes: Int = 0
    /// Raw values of the `MealType`s this recipe fits.
    var mealTypeValues: [String] = []
    /// Can be taken away and reheated, or eaten cold.
    var isPackable: Bool = false
    /// Days it keeps in the fridge once cooked.
    var fridgeDays: Int = 0
    var isFreezable: Bool = false
    var steps: [String] = []

    @Relationship(deleteRule: .cascade, inverse: \RecipeIngredient.recipe)
    var ingredients: [RecipeIngredient]? = []

    init(key: String, name: String, servings: Int, mealTypes: [MealType] = [], prepMinutes: Int = 0) {
        self.key = key
        self.name = name
        self.servings = servings
        self.prepMinutes = prepMinutes
        mealTypeValues = mealTypes.map(\.rawValue)
    }

    var mealTypes: [MealType] {
        mealTypeValues.compactMap(MealType.init(rawValue:))
    }

    /// Ingredients in the order the recipe lists them.
    var sortedIngredients: [RecipeIngredient] {
        (ingredients ?? []).sorted { $0.position < $1.position }
    }

    /// Nutrition of one serving, or `nil` while an ingredient has no food or can't be converted to grams.
    var nutritionPerServing: NutritionFacts? {
        var inputs: [IngredientInput] = []
        for ingredient in ingredients ?? [] {
            guard let input = ingredient.calculatorInput else { return nil }
            inputs.append(input)
        }
        return NutritionCalculator.nutritionPerServing(of: inputs, servings: servings)
    }
}
