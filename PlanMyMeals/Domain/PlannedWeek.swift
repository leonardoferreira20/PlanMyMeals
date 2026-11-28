/// A week as planned (CLAUDE.md, 4.2 and 4.4): where each meal is eaten that week, what's cooked and which
/// meals to keep when planning again. It starts as a copy of the week template and can then change on its
/// own, e.g. for a dinner at a restaurant.
nonisolated struct PlannedWeek: Equatable, Codable, Sendable {
    var pattern: WeekPattern
    /// Meals that start with soup when they're cooked at home.
    var soupMeals: Set<MealType>
    /// Estimates set for meals eaten out this week only, e.g. a restaurant instead of the canteen.
    var eatingOut: [MealSlotKey: EatingOutEstimate] = [:]
    var plan = WeekPlan()
    /// Meals kept as they are when planning again.
    var locked: Set<MealSlotKey> = []
    /// Changes each time the week is planned again, for another plan.
    var seed: UInt64 = 0
    /// The week's shopping list as ticked off; optional so weeks stored before it still read.
    var shopping: ShoppingState?

    /// Changes where `key` is eaten. A meal that's no longer cooked at home loses its dish and stops being
    /// kept, and one that's no longer eaten out loses its estimate.
    mutating func setStatus(_ status: SlotStatus, at key: MealSlotKey) {
        pattern.setStatus(status, on: key.day, for: key.meal)
        if !status.isCookedAtHome {
            plan.entries[key] = nil
            locked.remove(key)
        }
        if status != .eatingOut {
            eatingOut[key] = nil
        }
    }

    /// What the meal at `key` eaten out counts for: this week's estimate or, where it has none, the usual one.
    func eatingOutEstimate(at key: MealSlotKey, usual: [MealType: MealTarget]) -> MealTarget {
        let usual = usual[key.meal] ?? MealTarget(energyKcal: 0, protein: 0)
        let set = eatingOut[key]
        return MealTarget(energyKcal: set?.energyKcal ?? usual.energyKcal, protein: set?.protein ?? usual.protein)
    }

    /// The week's days as the planner sees them: only the meals in use count, and each meal eaten out gets
    /// this week's estimate or, where it has none, its usual one.
    func planDays(distribution: MealDistribution, usualEstimates: [MealType: MealTarget]) -> [PlanDay] {
        let meals = distribution.activeMeals
        return Weekday.allCases.map { day in
            var statuses: [MealType: SlotStatus] = [:]
            var estimates: [MealType: MealTarget] = [:]
            for meal in meals {
                let status = pattern.status(on: day, for: meal)
                statuses[meal] = status
                if status == .eatingOut {
                    estimates[meal] = eatingOutEstimate(at: MealSlotKey(day: day, meal: meal), usual: usualEstimates)
                }
            }
            return PlanDay(day: day, statuses: statuses, eatingOut: estimates)
        }
    }

    /// What to ask the planner for this week, with its locked meals.
    func request(
        targets: NutritionTargets,
        distribution: MealDistribution,
        recipes: [PlanRecipe],
        preferences: PlanPreferences,
        usualEstimates: [MealType: MealTarget]
    ) -> PlanRequest {
        PlanRequest(
            days: planDays(distribution: distribution, usualEstimates: usualEstimates),
            targets: targets,
            distribution: distribution,
            soupMeals: soupMeals,
            recipes: recipes,
            preferences: preferences,
            locked: plan.entries.filter { locked.contains($0.key) },
            seed: seed
        )
    }
}
