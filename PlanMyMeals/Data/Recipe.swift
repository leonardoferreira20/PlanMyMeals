import SwiftData

/// A recipe from the library. Its nutrition is always computed from the ingredients.
@Model
final class Recipe {
    /// Stable identifier used by the seed files, e.g. "frango-grelhado-arroz-brocolos".
    var key: String = ""
    var name: String = ""
    /// Raw value of the `RecipeCategory`.
    var categoryValue: String = RecipeCategory.other.rawValue
    /// Comes from the bundled library. The app refreshes these at every launch, so they aren't edited
    /// in place: to change one, duplicate it.
    var isLibrary: Bool = false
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

    init(
        key: String,
        name: String,
        servings: Int,
        category: RecipeCategory = .other,
        mealTypes: [MealType] = [],
        prepMinutes: Int = 0
    ) {
        self.key = key
        self.name = name
        self.servings = servings
        categoryValue = category.rawValue
        self.prepMinutes = prepMinutes
        mealTypeValues = mealTypes.map(\.rawValue)
    }

    var category: RecipeCategory {
        RecipeCategory(rawValue: categoryValue) ?? .other
    }

    var mealTypes: [MealType] {
        mealTypeValues.compactMap(MealType.init(rawValue:))
    }

    /// Ingredients in the order the recipe lists them.
    var sortedIngredients: [RecipeIngredient] {
        (ingredients ?? []).sorted { $0.position < $1.position }
    }

    /// Nutrition of one serving, or `nil` while an ingredient has no food, its food has no nutrition data
    /// or it can't be converted to grams.
    var nutritionPerServing: NutritionFacts? {
        var inputs: [IngredientInput] = []
        for ingredient in ingredients ?? [] {
            guard let input = ingredient.calculatorInput else { return nil }
            inputs.append(input)
        }
        return NutritionCalculator.nutritionPerServing(of: inputs, servings: servings)
    }
}
