import SwiftData

/// A food and its nutrition per 100 g, from the INSA food table or a branded product.
///
/// Like every model, it stays CloudKit-compatible: no unique constraints, a default for every
/// stored property and optional relationships.
@Model
final class Food {
    /// Stable identifier used by the seed files, e.g. "peito-frango".
    var key: String = ""
    var name: String = ""
    /// Raw value of a `StoreSection`.
    var sectionValue: String = StoreSection.other.rawValue

    /// Whether the nutrition values below are known. Foods missing from the INSA table start without them.
    var hasNutrition: Bool = false
    // Nutrition per 100 g of the edible part.
    var energyKcalPer100g: Double = 0
    var proteinPer100g: Double = 0
    var carbohydratesPer100g: Double = 0
    var fatPer100g: Double = 0
    var fiberPer100g: Double = 0

    var gramsPerPiece: Double?
    /// What one piece is, e.g. "fatia" or "dente". `nil` means a whole unit.
    var pieceName: String?
    var gramsPerMilliliter: Double?

    /// Grams in the usual package, for foods bought packed (e.g. 240 g drained in a can of beans).
    var packageGrams: Double?
    /// What the package is called, e.g. "lata".
    var packageName: String?

    /// The matching food of the INSA table, if the values come from there.
    var insaCode: String?
    var insaName: String?
    /// Where the nutrition values come from. The INSA terms ask for it to be shown with the values.
    var dataSource: String?
    /// Caveats about the values, e.g. which food of the table stands in for this one.
    var note: String?

    @Relationship(inverse: \RecipeIngredient.food)
    var recipeIngredients: [RecipeIngredient]? = []

    init(
        key: String,
        name: String,
        section: StoreSection = .other,
        nutritionPer100g: NutritionFacts?,
        conversion: FoodConversion = FoodConversion()
    ) {
        self.key = key
        self.name = name
        sectionValue = section.rawValue
        gramsPerPiece = conversion.gramsPerPiece
        gramsPerMilliliter = conversion.gramsPerMilliliter
        self.nutritionPer100g = nutritionPer100g
    }

    var section: StoreSection {
        StoreSection(rawValue: sectionValue) ?? .other
    }

    /// Nutrition per 100 g, or `nil` while the food has no data.
    var nutritionPer100g: NutritionFacts? {
        get {
            guard hasNutrition else { return nil }
            return NutritionFacts(
                energyKcal: energyKcalPer100g,
                protein: proteinPer100g,
                carbohydrates: carbohydratesPer100g,
                fat: fatPer100g,
                fiber: fiberPer100g
            )
        }
        set {
            let facts = newValue ?? .zero
            hasNutrition = newValue != nil
            energyKcalPer100g = facts.energyKcal
            proteinPer100g = facts.protein
            carbohydratesPer100g = facts.carbohydrates
            fatPer100g = facts.fat
            fiberPer100g = facts.fiber
        }
    }

    var conversion: FoodConversion {
        FoodConversion(gramsPerPiece: gramsPerPiece, gramsPerMilliliter: gramsPerMilliliter)
    }

    var package: FoodPackage? {
        guard let packageGrams, packageGrams > 0, let packageName else { return nil }
        return FoodPackage(grams: packageGrams, name: packageName)
    }
}
