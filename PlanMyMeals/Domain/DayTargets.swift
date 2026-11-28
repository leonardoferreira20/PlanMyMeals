/// What one day leaves for the meals cooked at home (CLAUDE.md, 4.2).
nonisolated enum DayTargets {
    /// Targets for each meal cooked at home (Casa or Marmita) on a day with these `statuses`: the day's
    /// targets minus what the meals eaten out add, shared among the home meals by `distribution`. Skipped
    /// meals get nothing, so their share goes to the others.
    ///
    /// - Parameters:
    ///   - statuses: the day's meals in use (`MealDistribution.activeMeals`) and where each one is eaten.
    ///   - eatingOut: the estimate of each meal eaten out; a missing one adds nothing.
    static func forMealsCookedAtHome(
        statuses: [MealType: SlotStatus],
        targets: NutritionTargets,
        distribution: MealDistribution,
        eatingOut: [MealType: MealTarget]
    ) -> [MealType: MealTarget] {
        let homeMeals = Set(statuses.filter { $0.value.isCookedAtHome }.keys)
        guard !homeMeals.isEmpty else { return [:] }

        var energyOut = 0.0
        var proteinOut = 0.0
        for (meal, status) in statuses where status == .eatingOut {
            energyOut += eatingOut[meal]?.energyKcal ?? 0
            proteinOut += eatingOut[meal]?.protein ?? 0
        }
        let leftForHome = NutritionTargets(
            energyKcal: max(targets.energyKcal - energyOut, 0),
            energyTolerance: targets.energyTolerance,
            protein: max(targets.protein - proteinOut, 0)
        )
        return distribution.split(leftForHome, among: homeMeals)
    }
}
