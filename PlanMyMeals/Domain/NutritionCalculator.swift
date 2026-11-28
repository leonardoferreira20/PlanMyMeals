/// One ingredient as the nutrition calculator sees it.
nonisolated struct IngredientInput: Equatable, Sendable {
    /// Nutrition per 100 g of the edible part, as in the food tables, or `nil` when the food has no data yet.
    var nutritionPer100g: NutritionFacts?
    var conversion: FoodConversion
    var quantity: Quantity
}

/// Computes nutrition from ingredients. Every calorie and protein figure in the app comes from here.
nonisolated enum NutritionCalculator {
    /// Nutrition of one ingredient, or `nil` when its quantity can't be converted to grams or the food has
    /// no nutrition data. "q.b." ingredients add nothing, with or without data.
    static func nutrition(of ingredient: IngredientInput) -> NutritionFacts? {
        if ingredient.quantity.unit == .toTaste {
            return .zero
        }
        guard let per100g = ingredient.nutritionPer100g,
              let grams = ingredient.quantity.grams(using: ingredient.conversion) else {
            return nil
        }
        return per100g.scaled(by: grams / 100)
    }

    /// Nutrition of one serving, or `nil` when there are no servings or an ingredient has no nutrition
    /// (see `nutrition(of:)`). Never returns a partial total.
    static func nutritionPerServing(of ingredients: [IngredientInput], servings: Int) -> NutritionFacts? {
        guard servings > 0 else { return nil }
        var total = NutritionFacts.zero
        for ingredient in ingredients {
            guard let facts = nutrition(of: ingredient) else { return nil }
            total = total + facts
        }
        return total.scaled(by: 1 / Double(servings))
    }
}
