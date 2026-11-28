/// How the day's targets are shared among meals, as a percentage for each one (CLAUDE.md, 4.1).
nonisolated struct MealDistribution: Equatable, Sendable {
    /// Percentage of the day for each meal; meals left out count as 0 %.
    var percentages: [MealType: Int]

    /// Breakfast 25 %, lunch 35 %, snack 10 %, dinner 30 % and no supper.
    static let standard = MealDistribution(percentages: [.breakfast: 25, .lunch: 35, .snack: 10, .dinner: 30, .supper: 0])

    func percentage(of meal: MealType) -> Int {
        max(percentages[meal] ?? 0, 0)
    }

    /// Sum of all the percentages. It should be 100, but `split` works in proportion either way.
    var total: Int {
        MealType.allCases.reduce(0) { $0 + percentage(of: $1) }
    }

    /// The meals with a share of the day, in order. The others are neither in the week template nor planned.
    var activeMeals: [MealType] {
        MealType.allCases.filter { percentage(of: $0) > 0 }
    }

    /// What `meal` eaten out is assumed to add to the day: the values set by hand, or else the meal's share
    /// of `targets`, as if it were eaten at home.
    func eatingOutEstimate(
        for meal: MealType,
        of targets: NutritionTargets,
        energyKcal: Double? = nil,
        protein: Double? = nil
    ) -> MealTarget {
        let share = split(targets)[meal] ?? MealTarget(energyKcal: 0, protein: 0)
        return MealTarget(energyKcal: energyKcal ?? share.energyKcal, protein: protein ?? share.protein)
    }

    /// Energy and protein for each of `meals`, in proportion to their percentages, so the day's targets
    /// are always shared out in full. Meals at 0 % get nothing, unless all of `meals` are at 0 %: then
    /// they share the day equally.
    func split(_ targets: NutritionTargets, among meals: Set<MealType> = Set(MealType.allCases)) -> [MealType: MealTarget] {
        let total = meals.reduce(0) { $0 + percentage(of: $1) }
        var targetsByMeal: [MealType: MealTarget] = [:]
        for meal in meals {
            let share = total > 0 ? Double(percentage(of: meal)) / Double(total) : 1 / Double(meals.count)
            targetsByMeal[meal] = MealTarget(energyKcal: targets.energyKcal * share, protein: targets.protein * share)
        }
        return targetsByMeal
    }

    static func == (lhs: MealDistribution, rhs: MealDistribution) -> Bool {
        MealType.allCases.allSatisfy { lhs.percentage(of: $0) == rhs.percentage(of: $0) }
    }
}

/// The part of the day's targets that one meal should cover.
nonisolated struct MealTarget: Equatable, Codable, Sendable {
    var energyKcal: Double
    var protein: Double
}
