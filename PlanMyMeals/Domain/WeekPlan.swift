/// One meal of the week.
nonisolated struct MealSlotKey: Hashable, Comparable, Identifiable, Codable, Sendable {
    var day: Weekday
    var meal: MealType

    var id: Self { self }

    static func < (lhs: MealSlotKey, rhs: MealSlotKey) -> Bool {
        (lhs.day.rawValue, lhs.meal.order) < (rhs.day.rawValue, rhs.meal.order)
    }
}

/// A recipe eaten at one meal.
nonisolated struct Dish: Hashable, Codable, Sendable {
    var recipeKey: String
    /// Servings of the recipe, from 0.5 to 2 in steps of 0.25 (`MealPlanner.portions`).
    var portion: Double
    /// The meal where it was cooked, when it's eaten from what was left there (sobras, or soup from a batch).
    var leftoverOf: MealSlotKey?
}

/// What one meal of the plan has: the main dish and, at lunch or dinner, maybe a soup to start.
nonisolated struct MealPlanEntry: Equatable, Codable, Sendable {
    var main: Dish
    var soup: Dish?
}

/// The dishes chosen for the meals cooked at home in a week.
nonisolated struct WeekPlan: Equatable, Codable, Sendable {
    var entries: [MealSlotKey: MealPlanEntry] = [:]

    /// The meals whose main dish is eaten from what was cooked at `key`.
    func leftovers(of key: MealSlotKey) -> [MealSlotKey] {
        entries.filter { $0.value.main.leftoverOf == key }.keys.sorted()
    }
}

/// An estimate set by hand for a meal eaten out. A missing value falls back to the usual one.
nonisolated struct EatingOutEstimate: Equatable, Codable, Sendable {
    var energyKcal: Double?
    var protein: Double?
}

/// A recipe as the planner sees it.
nonisolated struct PlanRecipe: Equatable, Sendable {
    var key: String
    var category: RecipeCategory
    var mealTypes: Set<MealType>
    /// Nutrition of one serving.
    var perServing: NutritionFacts
    /// Servings the recipe makes: more than one lets a dinner leave lunch for the next day.
    var servings: Int
    var prepMinutes: Int
    var isPackable: Bool
    /// Days it keeps in the fridge once cooked.
    var fridgeDays: Int
    /// Foods it uses, "q.b." left out.
    var foodKeys: Set<String>
    /// The food that brings the most protein (e.g. "peito-frango"), so dishes on nearby days vary it.
    var proteinSource: String?

    /// Breakfasts and snacks, which may repeat during the week; the other recipes are dishes.
    var isLight: Bool {
        category == .breakfast || category == .snack
    }

    /// The food of `ingredients` that brings the most protein; ties go to the first key in order.
    static func proteinSource(of ingredients: [(foodKey: String, input: IngredientInput)]) -> String? {
        var best: (foodKey: String, protein: Double)?
        for ingredient in ingredients.sorted(by: { $0.foodKey < $1.foodKey }) {
            guard let protein = NutritionCalculator.nutrition(of: ingredient.input)?.protein, protein > 0 else { continue }
            if protein > (best?.protein ?? 0) {
                best = (ingredient.foodKey, protein)
            }
        }
        return best?.foodKey
    }
}

/// What the planner avoids (CLAUDE.md, 4.1).
nonisolated struct PlanPreferences: Equatable, Sendable {
    /// Recipes with any of these foods are left out.
    var excludedFoodKeys: Set<String> = []
    /// Longest preparation, in minutes. Soups don't count: they're made in batches.
    var maxPrepMinutesOnWeekdays = 30
    var maxPrepMinutesOnWeekends = 30
}

/// One day as the planner sees it.
nonisolated struct PlanDay: Equatable, Sendable {
    var day: Weekday
    /// Where each meal in use is eaten.
    var statuses: [MealType: SlotStatus]
    /// The estimate of each meal eaten out.
    var eatingOut: [MealType: MealTarget] = [:]
}

/// Everything the planner needs to plan a week.
nonisolated struct PlanRequest: Sendable {
    var days: [PlanDay]
    var targets: NutritionTargets
    var distribution: MealDistribution
    /// Meals that start with soup when they're cooked at home: lunch, dinner or both.
    var soupMeals: Set<MealType> = []
    var recipes: [PlanRecipe]
    var preferences = PlanPreferences()
    /// Meals to keep as they are; the rest is planned around them.
    var locked: [MealSlotKey: MealPlanEntry] = [:]
    /// Another seed gives another plan for the same week.
    var seed: UInt64 = 0
}

/// How one day of a plan adds up.
nonisolated struct DaySummary: Equatable, Sendable {
    var energyKcal: Double
    var protein: Double
    /// Energy within the tolerance of the target and at least the protein target.
    var isWithinTargets: Bool
}
