extension Recipe {
    /// The recipe as the meal planner sees it, or nil while it has no nutrition.
    var planRecipe: PlanRecipe? {
        guard let perServing = nutritionPerServing else { return nil }
        let ingredients = sortedIngredients.compactMap { ingredient -> (foodKey: String, input: IngredientInput)? in
            guard let food = ingredient.food, let input = ingredient.calculatorInput else { return nil }
            return (food.key, input)
        }
        return PlanRecipe(
            key: key,
            category: category,
            mealTypes: Set(mealTypes),
            perServing: perServing,
            servings: servings,
            prepMinutes: prepMinutes,
            isPackable: isPackable,
            fridgeDays: fridgeDays,
            foodKeys: Set(ingredients.filter { $0.input.quantity.unit != .toTaste }.map(\.foodKey)),
            proteinSource: PlanRecipe.proteinSource(of: ingredients)
        )
    }
}
