import SwiftData

/// One ingredient line of a recipe: a food and how much of it.
@Model
final class RecipeIngredient {
    var amount: Double = 0
    /// Raw value of a `MeasureUnit`.
    var unitValue: String = "gram"
    /// Order in the recipe, because SwiftData doesn't keep the order of to-many relationships.
    var position: Int = 0

    var recipe: Recipe?
    var food: Food?

    init(food: Food, quantity: Quantity, position: Int) {
        self.food = food
        amount = quantity.amount
        unitValue = quantity.unit.rawValue
        self.position = position
    }

    /// The quantity, or `nil` if the stored unit is unknown.
    var quantity: Quantity? {
        MeasureUnit(rawValue: unitValue).map { Quantity(amount: amount, unit: $0) }
    }

    /// What the nutrition calculator needs, or `nil` while there's no food or no valid quantity.
    var calculatorInput: IngredientInput? {
        guard let food, let quantity else { return nil }
        return IngredientInput(nutritionPer100g: food.nutritionPer100g, conversion: food.conversion, quantity: quantity)
    }
}
