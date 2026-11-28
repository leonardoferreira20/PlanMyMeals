/// What one day should add up to (CLAUDE.md, 4.1): energy within a tolerance and a minimum of protein.
nonisolated struct NutritionTargets: Equatable, Sendable {
    var energyKcal: Double
    /// How far the day's energy may be from `energyKcal`, as a fraction: 0.05 is ±5 %.
    var energyTolerance: Double
    /// Minimum grams of protein.
    var protein: Double

    init(energyKcal: Double, energyTolerance: Double = 0.05, protein: Double) {
        self.energyKcal = energyKcal
        self.energyTolerance = energyTolerance
        self.protein = protein
    }

    /// The energy a day may have, e.g. 1900...2100 kcal for 2000 kcal ±5 %.
    var energyRange: ClosedRange<Double> {
        let tolerance = max(energyTolerance, 0)
        return energyKcal * (1 - tolerance)...energyKcal * (1 + tolerance)
    }

    /// Whether the values look like an adult's day rather than a typo.
    var isPlausible: Bool {
        (800...6000).contains(energyKcal) && (20...400).contains(protein)
    }
}
