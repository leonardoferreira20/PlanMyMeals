import SwiftData

/// A food and its nutrition per 100 g, from the INSA food table or a branded product.
///
/// Like every model, it stays CloudKit-compatible: no unique constraints, a default for every
/// stored property and optional relationships.
@Model
final class Food {
    /// Stable identifier used by the seed files, e.g. "peito-frango-cru".
    var key: String = ""
    var name: String = ""

    // Nutrition per 100 g of the edible part.
    var energyKcalPer100g: Double = 0
    var proteinPer100g: Double = 0
    var carbohydratesPer100g: Double = 0
    var fatPer100g: Double = 0
    var fiberPer100g: Double = 0

    var gramsPerPiece: Double?
    var gramsPerMilliliter: Double?

    @Relationship(inverse: \RecipeIngredient.food)
    var recipeIngredients: [RecipeIngredient]? = []

    init(key: String, name: String, nutritionPer100g: NutritionFacts, conversion: FoodConversion = FoodConversion()) {
        self.key = key
        self.name = name
        energyKcalPer100g = nutritionPer100g.energyKcal
        proteinPer100g = nutritionPer100g.protein
        carbohydratesPer100g = nutritionPer100g.carbohydrates
        fatPer100g = nutritionPer100g.fat
        fiberPer100g = nutritionPer100g.fiber
        gramsPerPiece = conversion.gramsPerPiece
        gramsPerMilliliter = conversion.gramsPerMilliliter
    }

    var nutritionPer100g: NutritionFacts {
        NutritionFacts(
            energyKcal: energyKcalPer100g,
            protein: proteinPer100g,
            carbohydrates: carbohydratesPer100g,
            fat: fatPer100g,
            fiber: fiberPer100g
        )
    }

    var conversion: FoodConversion {
        FoodConversion(gramsPerPiece: gramsPerPiece, gramsPerMilliliter: gramsPerMilliliter)
    }
}
