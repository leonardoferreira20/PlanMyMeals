import Foundation
import Observation
import SwiftData

/// The state of the plan screen: the week on show, its plan and what can be done to it (CLAUDE.md, 4.4).
///
/// Every change is saved at once. Changing a meal by hand keeps it ("bloqueada") and adjusts the portions
/// of the rest; planning again keeps the locked meals and changes the others.
@Observable
final class PlanScreenModel {
    let profile: UserProfile
    let template: WeekTemplate

    /// Monday of the week on show.
    private(set) var weekStart: Date
    /// The week on show, or nil while it hasn't been planned.
    private(set) var week: PlannedWeek?
    /// The recipes that can be planned, by key.
    private(set) var recipes: [String: PlanRecipe] = [:]
    /// The name of every recipe, by key.
    private(set) var recipeNames: [String: String] = [:]
    /// Where the nutrition values of the foods come from, to show with them (an INSA condition of use).
    private(set) var dataSources: [String] = []
    /// The recipes and foods as the shopping list sees them, by key.
    private(set) var shoppingRecipes: [String: ShoppingRecipe] = [:]
    private(set) var shoppingFoods: [String: ShoppingFood] = [:]
    /// The chosen supermarkets, in order.
    private(set) var stores: [StoreChoice] = []

    private let context: ModelContext
    private let calendar: Calendar
    private var record: Week?

    init(context: ModelContext, today: Date = .now, calendar: Calendar = .current) {
        self.context = context
        self.calendar = calendar
        profile = (try? UserProfile.fetchOrCreate(in: context)) ?? UserProfile()
        template = (try? WeekTemplate.fetchOrCreate(in: context)) ?? WeekTemplate()
        weekStart = WeekDates.start(of: today, calendar: calendar)
        refresh()
    }

    /// Reads the recipes and the week on show again, e.g. when the screen comes back.
    func refresh() {
        let allRecipes = (try? context.fetch(FetchDescriptor<Recipe>())) ?? []
        recipes = Dictionary(allRecipes.compactMap(\.planRecipe).map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
        recipeNames = Dictionary(allRecipes.map { ($0.key, $0.name) }, uniquingKeysWith: { first, _ in first })
        let foods = (try? context.fetch(FetchDescriptor<Food>())) ?? []
        dataSources = Set(foods.compactMap(\.dataSource)).sorted()
        shoppingFoods = Dictionary(foods.map { food in
            (food.key, ShoppingFood(
                key: food.key,
                name: food.name,
                section: food.section,
                conversion: food.conversion,
                pieceName: food.pieceName,
                package: food.package
            ))
        }, uniquingKeysWith: { first, _ in first })
        shoppingRecipes = Dictionary(allRecipes.map { recipe in
            (recipe.key, ShoppingRecipe(
                key: recipe.key,
                servings: recipe.servings,
                ingredients: recipe.sortedIngredients.compactMap { ingredient in
                    guard let food = ingredient.food, let quantity = ingredient.quantity else { return nil }
                    return ShoppingIngredient(foodKey: food.key, quantity: quantity)
                }
            ))
        }, uniquingKeysWith: { first, _ in first })
        let supermarkets = (try? context.fetch(FetchDescriptor<Supermarket>(sortBy: [SortDescriptor(\.sortIndex)]))) ?? []
        stores = supermarkets.filter(\.isSelected).map(\.choice)
        loadWeek()
    }

    // MARK: Shopping list

    /// The foods the week's plan needs.
    var shoppingLines: [ShoppingLine] {
        guard let week else { return [] }
        return ShoppingCalculator.lines(for: week.plan, recipes: shoppingRecipes, foods: shoppingFoods)
    }

    var shopping: ShoppingState {
        week?.shopping ?? ShoppingState()
    }

    func isBought(_ foodKey: String) -> Bool {
        shopping.bought.contains(foodKey)
    }

    func setBought(_ isBought: Bool, foodKey: String) {
        updateShopping { shopping in
            if isBought {
                shopping.bought.insert(foodKey)
            } else {
                shopping.bought.remove(foodKey)
            }
        }
    }

    func addExtra(named name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        updateShopping { $0.extras.append(ExtraItem(id: UUID().uuidString, name: name)) }
    }

    func setBought(_ isBought: Bool, extra id: String) {
        updateShopping { shopping in
            if let index = shopping.extras.firstIndex(where: { $0.id == id }) {
                shopping.extras[index].isBought = isBought
            }
        }
    }

    func removeExtras(at offsets: IndexSet) {
        updateShopping { $0.extras.remove(atOffsets: offsets) }
    }

    private func updateShopping(_ change: (inout ShoppingState) -> Void) {
        guard var week else { return }
        var shopping = week.shopping ?? ShoppingState()
        change(&shopping)
        week.shopping = shopping
        save(week)
    }

    // MARK: The week on show

    func showWeek(byAdding weeks: Int) {
        weekStart = calendar.date(byAdding: .weekOfYear, value: weeks, to: weekStart) ?? weekStart
        loadWeek()
    }

    /// Weeks from the current one: 0 for this week, 1 for the next one.
    var weekOffset: Int {
        let thisWeek = WeekDates.start(of: .now, calendar: calendar)
        return calendar.dateComponents([.weekOfYear], from: thisWeek, to: weekStart).weekOfYear ?? 0
    }

    func date(of day: Weekday) -> Date {
        WeekDates.date(of: day, inWeekStarting: weekStart, calendar: calendar)
    }

    /// The meals in use, in order.
    var meals: [MealType] {
        profile.distribution.activeMeals
    }

    // MARK: Reading the plan

    var canPlan: Bool {
        profile.targets != nil
    }

    func status(at key: MealSlotKey) -> SlotStatus {
        (week?.pattern ?? template.pattern).status(on: key.day, for: key.meal)
    }

    func entry(at key: MealSlotKey) -> MealPlanEntry? {
        week?.plan.entries[key]
    }

    func isLocked(_ key: MealSlotKey) -> Bool {
        week?.locked.contains(key) ?? false
    }

    /// The meals that eat what's left of the dish cooked at `key`.
    func leftovers(of key: MealSlotKey) -> [MealSlotKey] {
        week?.plan.leftovers(of: key) ?? []
    }

    func name(of dish: Dish) -> String {
        recipeNames[dish.recipeKey] ?? "Receita que já não existe"
    }

    func nutrition(of dish: Dish) -> NutritionFacts? {
        recipes[dish.recipeKey]?.perServing.scaled(by: dish.portion)
    }

    /// The recipe, to show it.
    func recipe(withKey key: String) -> Recipe? {
        try? context.fetch(FetchDescriptor<Recipe>(predicate: #Predicate { $0.key == key })).first
    }

    /// What the meal at `key` eaten out counts for.
    func estimate(at key: MealSlotKey) -> MealTarget {
        week?.eatingOutEstimate(at: key, usual: usualEstimates) ?? usualEstimates[key.meal] ?? MealTarget(energyKcal: 0, protein: 0)
    }

    /// The estimate set for the meal at `key` this week only.
    func estimateSetThisWeek(at key: MealSlotKey) -> EatingOutEstimate? {
        week?.eatingOut[key]
    }

    /// The usual estimate of each meal eaten out, from the week template.
    var usualEstimates: [MealType: MealTarget] {
        guard let targets = profile.targets else { return [:] }
        return template.eatingOutEstimates(targets: targets, distribution: profile.distribution)
    }

    func summary(on day: Weekday) -> DaySummary? {
        guard let week, let request = request(for: week),
              let planDay = request.days.first(where: { $0.day == day })
        else { return nil }
        return MealPlanner.summary(of: week.plan, on: planDay, request: request)
    }

    /// Whether some meal cooked at home has no dish or some day misses its targets.
    var needsAdjusting: Bool {
        guard week != nil else { return false }
        let missingDish = Weekday.allCases.contains { day in
            meals.contains { meal in
                let key = MealSlotKey(day: day, meal: meal)
                return status(at: key).isCookedAtHome && entry(at: key) == nil
            }
        }
        return missingDish || Weekday.allCases.contains { summary(on: $0)?.isWithinTargets == false }
    }

    /// The dishes that could go in `key`, best first.
    func alternatives(at key: MealSlotKey) -> [Dish] {
        guard let week, let request = request(for: week) else { return [] }
        return MealPlanner.alternatives(at: key, in: week.plan, for: request)
    }

    // MARK: Changing the plan

    /// Plans the week on show for the first time, from the week template.
    func generate() {
        guard canPlan else { return }
        var week = PlannedWeek(pattern: template.pattern, soupMeals: template.soupMeals, seed: firstSeed)
        week.plan = plan(week)
        save(week)
    }

    /// Plans the week again with another seed, keeping the locked meals.
    func regenerate() {
        guard var week else { return }
        week.seed &+= 1
        week.plan = plan(week)
        save(week)
    }

    /// Starts the week over from the week template, as it is now.
    func restartFromTemplate() {
        guard canPlan else { return }
        var week = PlannedWeek(pattern: template.pattern, soupMeals: template.soupMeals, seed: (self.week?.seed ?? firstSeed) &+ 1)
        week.plan = plan(week)
        save(week)
    }

    /// Gives a dish to meals that have none and chooses the portions again, keeping every dish.
    func adjustPlan() {
        guard var week else { return }
        adjust(&week)
        save(week)
    }

    func setStatus(_ status: SlotStatus, at key: MealSlotKey) {
        guard var week, status != self.status(at: key) else { return }
        week.setStatus(status, at: key)
        adjust(&week)
        save(week)
    }

    func setEstimate(_ estimate: EatingOutEstimate, at key: MealSlotKey) {
        guard var week else { return }
        week.eatingOut[key] = estimate.energyKcal == nil && estimate.protein == nil ? nil : estimate
        adjust(&week)
        save(week)
    }

    func setLocked(_ isLocked: Bool, at key: MealSlotKey) {
        guard var week, week.plan.entries[key] != nil else { return }
        if isLocked {
            week.locked.insert(key)
        } else {
            week.locked.remove(key)
        }
        save(week)
    }

    /// Changes the portion of the dish at `key`, which is then kept; the rest of the week adjusts.
    func setPortion(_ portion: Double, at key: MealSlotKey) {
        guard var week, week.plan.entries[key] != nil else { return }
        week.plan.entries[key]?.main.portion = portion
        week.locked.insert(key)
        adjust(&week)
        save(week)
    }

    /// Puts `dish` at `key` and keeps it there; its portion and the rest of the week adjust around it.
    func replace(at key: MealSlotKey, with dish: Dish) {
        guard var week else { return }
        var entry = week.plan.entries[key] ?? MealPlanEntry(main: dish)
        entry.main = dish
        week.plan.entries[key] = entry
        week.locked.remove(key)
        adjust(&week)
        week.locked.insert(key)
        save(week)
    }

    // MARK: Private

    /// A seed of its own for each week, so different weeks get different plans.
    private var firstSeed: UInt64 {
        UInt64(max(weekStart.timeIntervalSinceReferenceDate / (7 * 24 * 3600), 0))
    }

    private func request(for week: PlannedWeek) -> PlanRequest? {
        guard let targets = profile.targets else { return nil }
        return week.request(
            targets: targets,
            distribution: profile.distribution,
            recipes: Array(recipes.values),
            preferences: profile.planPreferences,
            usualEstimates: usualEstimates
        )
    }

    private func plan(_ week: PlannedWeek) -> WeekPlan {
        guard let request = request(for: week) else { return week.plan }
        return MealPlanner.plan(request)
    }

    private func adjust(_ week: inout PlannedWeek) {
        guard let request = request(for: week) else { return }
        week.plan = MealPlanner.adjust(week.plan, to: request)
    }

    private func loadWeek() {
        let start = weekStart
        record = try? context.fetch(FetchDescriptor<Week>(predicate: #Predicate { $0.startDate == start })).first
        week = record?.state
    }

    private func save(_ week: PlannedWeek) {
        self.week = week
        if let record {
            record.state = week
        } else {
            let record = Week(startDate: weekStart, state: week)
            context.insert(record)
            self.record = record
        }
        try? context.save()
    }
}
