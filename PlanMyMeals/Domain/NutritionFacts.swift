/// Energy and macronutrients of a given amount of food.
///
/// Values are absolute (kcal and grams), so they can be scaled and added up.
nonisolated struct NutritionFacts: Equatable, Codable, Sendable {
    var energyKcal: Double
    var protein: Double
    var carbohydrates: Double
    var fat: Double
    var fiber: Double

    init(energyKcal: Double, protein: Double, carbohydrates: Double = 0, fat: Double = 0, fiber: Double = 0) {
        self.energyKcal = energyKcal
        self.protein = protein
        self.carbohydrates = carbohydrates
        self.fat = fat
        self.fiber = fiber
    }

    static let zero = NutritionFacts(energyKcal: 0, protein: 0)

    /// These values multiplied by `factor`, e.g. 1.5 for one and a half portions.
    func scaled(by factor: Double) -> NutritionFacts {
        NutritionFacts(
            energyKcal: energyKcal * factor,
            protein: protein * factor,
            carbohydrates: carbohydrates * factor,
            fat: fat * factor,
            fiber: fiber * factor
        )
    }

    static func + (lhs: NutritionFacts, rhs: NutritionFacts) -> NutritionFacts {
        NutritionFacts(
            energyKcal: lhs.energyKcal + rhs.energyKcal,
            protein: lhs.protein + rhs.protein,
            carbohydrates: lhs.carbohydrates + rhs.carbohydrates,
            fat: lhs.fat + rhs.fat,
            fiber: lhs.fiber + rhs.fiber
        )
    }
}
