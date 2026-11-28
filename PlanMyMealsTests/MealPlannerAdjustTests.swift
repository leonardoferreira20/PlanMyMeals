import Testing
@testable import PlanMyMeals

/// Changing a planned week by hand: adjusting, planning again and the alternatives of a meal.
struct MealPlannerAdjustTests {
    private let library: [PlanRecipe]
    private let recipes: [String: PlanRecipe]
    private let thursdayDinner = MealSlotKey(day: .thursday, meal: .dinner)
    private let fridayLunch = MealSlotKey(day: .friday, meal: .lunch)

    init() throws {
        library = try PlanFixtures.libraryRecipes()
        recipes = Dictionary(library.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private func request(_ week: PlannedWeek) -> PlanRequest {
        week.request(
            targets: NutritionTargets(energyKcal: 2200, protein: 145),
            distribution: .standard,
            recipes: library,
            preferences: PlanPreferences(),
            usualEstimates: [.lunch: MealTarget(energyKcal: 800, protein: 35), .dinner: MealTarget(energyKcal: 1000, protein: 40)]
        )
    }

    /// The proposed week, planned.
    private func plannedWeek() -> PlannedWeek {
        var week = PlannedWeek(pattern: .standard, soupMeals: [.dinner], seed: 1)
        week.plan = MealPlanner.plan(request(week))
        return week
    }

    @Test func aDinnerOutKeepsTheOtherDishesAndBalancesItsDay() throws {
        var week = plannedWeek()
        let before = week.plan
        // In the proposed week, Friday's lunch is what's left of Thursday's dinner.
        #expect(before.entries[fridayLunch]?.main.leftoverOf == thursdayDinner)

        week.setStatus(.eatingOut, at: thursdayDinner)
        let after = MealPlanner.adjust(week.plan, to: request(week))

        #expect(after.entries[thursdayDinner] == nil)
        // Only Thursday may swap dishes to make up for the dinner out.
        for (key, entry) in after.entries where key.day != .thursday {
            #expect(entry.main.recipeKey == before.entries[key]?.main.recipeKey, "\(key)")
        }
        // Friday's lunch is still the same dish, now cooked on Friday.
        #expect(after.entries[fridayLunch]?.main.leftoverOf == nil)
        let thursday = try #require(request(week).days.first { $0.day == .thursday })
        #expect(MealPlanner.summary(of: after, on: thursday, request: request(week)).isWithinTargets)
    }

    @Test func soupsWhoseBatchWasEatenOutJoinTheNextBatch() {
        var week = PlannedWeek(pattern: .standard, soupMeals: [.dinner], seed: 1)
        week.plan = MealPlanner.plan(request(week))
        let mondayDinner = MealSlotKey(day: .monday, meal: .dinner)

        week.setStatus(.eatingOut, at: mondayDinner)
        let after = MealPlanner.adjust(week.plan, to: request(week))

        // Only one meal cooks each batch: no two meals in a row cook the same soup.
        let cooking = after.entries.filter { $0.value.soup != nil && $0.value.soup?.leftoverOf == nil }.keys.sorted()
        for (first, second) in zip(cooking, cooking.dropFirst()) {
            #expect(after.entries[first]?.soup?.recipeKey != after.entries[second]?.soup?.recipeKey || second.day.rawValue - first.day.rawValue > 3, "\(first) \(second)")
        }
    }

    @Test func aMealBackHomeGetsADish() {
        var week = plannedWeek()
        week.setStatus(.eatingOut, at: thursdayDinner)
        week.plan = MealPlanner.adjust(week.plan, to: request(week))

        week.setStatus(.home, at: thursdayDinner)
        let after = MealPlanner.adjust(week.plan, to: request(week))

        #expect(after.entries[thursdayDinner] != nil)
        #expect(after.entries[thursdayDinner]?.soup != nil)
    }

    @Test func lockedMealsKeepTheirPortion() {
        var week = plannedWeek()
        let mondayLunch = MealSlotKey(day: .monday, meal: .lunch)
        week.plan.entries[mondayLunch]?.main.portion = 2
        week.locked = [mondayLunch]

        let after = MealPlanner.adjust(week.plan, to: request(week))

        #expect(after.entries[mondayLunch]?.main.portion == 2)
    }

    @Test func planningAgainKeepsTheLockedMealsAndChangesTheOthers() {
        var week = plannedWeek()
        let before = week.plan
        week.locked = [thursdayDinner]
        week.seed += 1

        let after = MealPlanner.plan(request(week))

        #expect(after.entries[thursdayDinner] == before.entries[thursdayDinner])
        #expect(after != before)
    }

    @Test func alternativesFitTheMeal() throws {
        let week = plannedWeek()
        let wednesdayLunch = MealSlotKey(day: .wednesday, meal: .lunch)

        let alternatives = MealPlanner.alternatives(at: wednesdayLunch, in: week.plan, for: request(week))

        #expect(alternatives.count > 10)
        for dish in alternatives {
            let recipe = try #require(recipes[dish.recipeKey])
            #expect(recipe.mealTypes.contains(.lunch), "\(dish.recipeKey)")
            #expect(recipe.isPackable, "\(dish.recipeKey)")
        }
        // What's left of Tuesday's dinner is one of the options.
        #expect(alternatives.contains { $0.leftoverOf == MealSlotKey(day: .tuesday, meal: .dinner) })
    }
}
