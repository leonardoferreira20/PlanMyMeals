/// Chooses a recipe and a portion for every meal cooked at home in a week (CLAUDE.md, 4.4).
///
/// The same request, seed included, always gives the same plan. Soups come first, in batches that keep in
/// the fridge. Then, day by day, each meal gets the dish that best fits its share of the day without
/// repeating the week (a dinner's leftovers are preferred for the next day's lunch), and the day's
/// portions are chosen together so that it lands within the energy range with enough protein. When it
/// still doesn't, a dish is swapped for one of the next best while that brings the day closer.
nonisolated enum MealPlanner {
    /// The portions the planner can choose, in servings.
    static let portions: [Double] = [0.5, 0.75, 1, 1.25, 1.5, 1.75, 2]

    static func plan(_ request: PlanRequest) -> WeekPlan {
        var planner = Planner(request: request)
        planner.planWeek()
        return planner.plan
    }

    /// Fits `plan` to `request` again, keeping its dishes where it can: meals no longer cooked at home lose
    /// theirs, meals now cooked at home get one, leftovers whose meal changed are cooked where they're eaten,
    /// and the portions of the meals that aren't locked are chosen again, day by day. Only on a day that
    /// still misses its targets are dishes that aren't locked swapped.
    static func adjust(_ plan: WeekPlan, to request: PlanRequest) -> WeekPlan {
        var planner = Planner(request: request)
        planner.adjust(plan)
        return planner.plan
    }

    /// The dishes that could go in `key` of `plan`, best first, by the rules of the planner.
    static func alternatives(at key: MealSlotKey, in plan: WeekPlan, for request: PlanRequest) -> [Dish] {
        var planner = Planner(request: request)
        return planner.alternatives(at: key, in: plan)
    }

    /// How `day` of `plan` adds up, meals eaten out included.
    static func summary(of plan: WeekPlan, on day: PlanDay, request: PlanRequest) -> DaySummary {
        let recipes = Dictionary(request.recipes.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
        return summary(of: plan, on: day, targets: request.targets, recipes: recipes)
    }

    fileprivate static func summary(
        of plan: WeekPlan,
        on day: PlanDay,
        targets: NutritionTargets,
        recipes: [String: PlanRecipe]
    ) -> DaySummary {
        var energy = 0.0
        var protein = 0.0
        for meal in MealType.allCases {
            switch day.statuses[meal] {
            case .eatingOut?:
                energy += day.eatingOut[meal]?.energyKcal ?? 0
                protein += day.eatingOut[meal]?.protein ?? 0
            case .home?, .packed?:
                guard let entry = plan.entries[MealSlotKey(day: day.day, meal: meal)] else { continue }
                for dish in [entry.soup, entry.main].compactMap({ $0 }) {
                    guard let recipe = recipes[dish.recipeKey] else { continue }
                    energy += recipe.perServing.energyKcal * dish.portion
                    protein += recipe.perServing.protein * dish.portion
                }
            default:
                continue
            }
        }
        return DaySummary(
            energyKcal: energy,
            protein: protein,
            isWithinTargets: targets.energyRange.contains(energy) && protein >= targets.protein
        )
    }
}

/// The planner's working state for one request.
nonisolated private struct Planner {
    let request: PlanRequest
    /// Every recipe of the request, by key (the recipes of locked meals included).
    let recipes: [String: PlanRecipe]
    /// The recipes that can be chosen, in key order so that the plan doesn't depend on the input's order.
    let candidates: [PlanRecipe]
    let days: [PlanDay]
    let statuses: [Weekday: [MealType: SlotStatus]]
    var plan = WeekPlan()
    var random: SeededRandom
    /// What the main dish of each meal should cover: the meal's share of the day, minus the soup.
    var mainTargets: [MealSlotKey: MealTarget] = [:]

    init(request: PlanRequest) {
        self.request = request
        recipes = Dictionary(request.recipes.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
        candidates = recipes.values
            .filter { $0.perServing.energyKcal > 0 && $0.foodKeys.isDisjoint(with: request.preferences.excludedFoodKeys) }
            .sorted { $0.key < $1.key }
        days = request.days.sorted { $0.day.rawValue < $1.day.rawValue }
        statuses = Dictionary(days.map { ($0.day, $0.statuses) }, uniquingKeysWith: { first, _ in first })
        random = SeededRandom(seed: request.seed)
        for day in days {
            for meal in MealType.allCases where day.statuses[meal]?.isCookedAtHome == true {
                let key = MealSlotKey(day: day.day, meal: meal)
                if let locked = request.locked[key] {
                    plan.entries[key] = locked
                }
            }
        }
    }

    mutating func planWeek() {
        let soups = missingSoups()
        for day in days {
            planMeals(of: day, soups: soups)
            settle(day)
        }
        repairLeftovers()
    }

    mutating func adjust(_ previous: WeekPlan) {
        for (key, entry) in previous.entries where plan.entries[key] == nil && isCookedAtHome(key) {
            var entry = entry
            if !request.soupMeals.contains(key.meal) {
                entry.soup = nil
            }
            plan.entries[key] = entry
        }
        repairLeftovers()
        let soups = missingSoups()
        for (key, soup) in soups where plan.entries[key] != nil {
            plan.entries[key]?.soup = soup
        }
        for day in days {
            planMeals(of: day, soups: soups)
            settle(day)
        }
        repairLeftovers()
    }

    mutating func alternatives(at key: MealSlotKey, in previous: WeekPlan) -> [Dish] {
        plan = previous
        guard let day = days.first(where: { $0.day == key.day }),
              let status = day.statuses[key.meal], status.isCookedAtHome
        else { return [] }
        setMainTargets(of: day, soups: [:])
        return rankedDishes(for: key, status: status)
    }

    func isCookedAtHome(_ key: MealSlotKey) -> Bool {
        statuses[key.day]?[key.meal]?.isCookedAtHome == true
    }

    /// The meals of `day` with a dish that isn't locked, in order.
    func freeMeals(of day: PlanDay) -> [MealSlotKey] {
        MealType.allCases
            .map { MealSlotKey(day: day.day, meal: $0) }
            .filter { plan.entries[$0] != nil && request.locked[$0] == nil }
    }

    // MARK: Soups

    /// Soups for the meals that should start with one but have none, in batches: a soup is cooked at the
    /// first meal of its batch and covers the next ones while it keeps in the fridge and has servings left.
    /// A meal joins the batch cooked before it, locked meals' batches included, or starts the next one.
    mutating func missingSoups() -> [MealSlotKey: Dish] {
        let soups = candidates.filter { $0.category == .soup }
        guard !soups.isEmpty else { return [:] }

        var added: [MealSlotKey: Dish] = [:]
        var lastCooking: (key: MealSlotKey, recipe: PlanRecipe)?
        var next = Int(random.next() % UInt64(soups.count))
        for key in mealsWithSoup() {
            if let soup = plan.entries[key]?.soup {
                if soup.leftoverOf == nil, let recipe = recipes[soup.recipeKey] {
                    lastCooking = (key, recipe)
                }
                continue
            }
            guard request.locked[key] == nil else { continue }
            if let cooking = lastCooking,
               key.day.rawValue - cooking.key.day.rawValue <= cooking.recipe.fridgeDays,
               servings(cookedAt: cooking.key, added: added) < cooking.recipe.servings {
                added[key] = Dish(recipeKey: cooking.recipe.key, portion: 1, leftoverOf: cooking.key)
            } else {
                var soup = soups[next % soups.count]
                next += 1
                if soup.key == lastCooking?.recipe.key, soups.count > 1 {
                    soup = soups[next % soups.count]
                    next += 1
                }
                added[key] = Dish(recipeKey: soup.key, portion: 1)
                lastCooking = (key, soup)
            }
        }
        return added
    }

    /// The meals that start with soup this week, in order.
    func mealsWithSoup() -> [MealSlotKey] {
        days.flatMap { day in
            MealType.allCases.compactMap { meal -> MealSlotKey? in
                let startsWithSoup = request.soupMeals.contains(meal) && day.statuses[meal]?.isCookedAtHome == true
                return startsWithSoup ? MealSlotKey(day: day.day, meal: meal) : nil
            }
        }
    }

    /// How many meals eat from the soup cooked at `key`, that one and the new ones in `added` included.
    func servings(cookedAt key: MealSlotKey, added: [MealSlotKey: Dish]) -> Int {
        let planned = plan.entries.values.filter { $0.soup?.leftoverOf == key }.count
        let new = added.values.filter { $0.leftoverOf == key }.count
        return 1 + planned + new
    }

    // MARK: Choosing dishes

    /// Gives a dish to each meal of `day` cooked at home that has none and isn't locked.
    mutating func planMeals(of day: PlanDay, soups: [MealSlotKey: Dish]) {
        setMainTargets(of: day, soups: soups)
        for meal in MealType.allCases {
            let key = MealSlotKey(day: day.day, meal: meal)
            guard let status = day.statuses[meal], status.isCookedAtHome,
                  plan.entries[key] == nil, request.locked[key] == nil,
                  let dish = rankedDishes(for: key, status: status).first
            else { continue }
            plan.entries[key] = MealPlanEntry(main: dish, soup: soups[key])
        }
    }

    /// Sets what the main dish of each meal of `day` cooked at home should cover.
    mutating func setMainTargets(of day: PlanDay, soups: [MealSlotKey: Dish]) {
        let shares = DayTargets.forMealsCookedAtHome(
            statuses: day.statuses,
            targets: request.targets,
            distribution: request.distribution,
            eatingOut: day.eatingOut
        )
        for meal in MealType.allCases {
            guard let share = shares[meal] else { continue }
            let key = MealSlotKey(day: day.day, meal: meal)
            mainTargets[key] = mainTarget(share, soup: plan.entries[key]?.soup ?? soups[key])
        }
    }

    /// `share` without what `soup` brings, but never less than a quarter of it.
    func mainTarget(_ share: MealTarget, soup: Dish?) -> MealTarget {
        guard let soup, let recipe = recipes[soup.recipeKey] else { return share }
        let soupNutrition = recipe.perServing.scaled(by: soup.portion)
        return MealTarget(
            energyKcal: max(share.energyKcal - soupNutrition.energyKcal, share.energyKcal / 4),
            protein: max(share.protein - soupNutrition.protein, 0)
        )
    }

    /// The dishes that could go in `key`, best first.
    mutating func rankedDishes(for key: MealSlotKey, status: SlotStatus) -> [Dish] {
        guard let target = mainTargets[key] else { return [] }
        let foodsInPlan = foods(except: key)
        var options: [(score: Double, dish: Dish)] = []
        if let leftover = leftover(for: key, status: status), let recipe = recipes[leftover.recipeKey] {
            // Eating what's left needs no cooking.
            let dish = Dish(recipeKey: recipe.key, portion: bestPortion(recipe, target), leftoverOf: leftover.cookedAt)
            options.append((fit(recipe, target) - 0.5, dish))
        }
        for recipe in candidates where fits(recipe, at: key, status: status) {
            var score = fit(recipe, target) + repetition(of: recipe, at: key)
            score -= 0.15 * share(of: recipe, in: foodsInPlan)
            if key.meal == .dinner, canLeaveLunch(recipe, after: key) {
                score -= 0.2
            }
            score += 0.25 * random.unit()
            options.append((score, Dish(recipeKey: recipe.key, portion: bestPortion(recipe, target))))
        }
        return options
            .sorted { ($0.score, $0.dish.recipeKey) < ($1.score, $1.dish.recipeKey) }
            .map(\.dish)
    }

    func fits(_ recipe: PlanRecipe, at key: MealSlotKey, status: SlotStatus) -> Bool {
        let preferences = request.preferences
        let maxMinutes = key.day.isWeekend ? preferences.maxPrepMinutesOnWeekends : preferences.maxPrepMinutesOnWeekdays
        return recipe.category != .soup
            && recipe.mealTypes.contains(key.meal)
            && (status != .packed || recipe.isPackable)
            && recipe.prepMinutes <= maxMinutes
    }

    /// The servings of `recipe`, within the allowed portions, closest to the energy of `target`.
    func bestPortion(_ recipe: PlanRecipe, _ target: MealTarget) -> Double {
        guard recipe.perServing.energyKcal > 0 else { return 1 }
        let servings = (target.energyKcal / recipe.perServing.energyKcal * 4).rounded() / 4
        return min(max(servings, MealPlanner.portions.first ?? 0.5), MealPlanner.portions.last ?? 2)
    }

    /// How well `recipe` covers `target` at its best portion: 0 is perfect, and missing protein counts.
    func fit(_ recipe: PlanRecipe, _ target: MealTarget) -> Double {
        let nutrition = recipe.perServing.scaled(by: bestPortion(recipe, target))
        let energyGap = abs(nutrition.energyKcal - target.energyKcal) / max(target.energyKcal, 1)
        let proteinGap = (nutrition.protein - target.protein) / max(target.protein, 1)
        return energyGap + (proteinGap < 0 ? -proteinGap : -0.2 * min(proteinGap, 0.5))
    }

    /// How much `recipe` at `key` would repeat the week. Dishes are cooked once a week and breakfasts and
    /// snacks twice, nothing is cooked again on the same day or the day next to it, and dishes avoid the
    /// protein source of the dishes eaten that day or the days next to it.
    func repetition(of recipe: PlanRecipe, at key: MealSlotKey) -> Double {
        let cookedOn = plan.entries.compactMap { slot, entry in
            slot != key && entry.main.recipeKey == recipe.key && entry.main.leftoverOf == nil ? slot.day.rawValue : nil
        }
        var score = Double(cookedOn.count) * (recipe.isLight ? 0.4 : 1)
        if cookedOn.count >= (recipe.isLight ? 2 : 1) {
            score += 2
        }
        if cookedOn.contains(key.day.rawValue) {
            score += 2
        }
        if cookedOn.contains(where: { abs($0 - key.day.rawValue) == 1 }) {
            score += recipe.isLight ? 0.6 : 2
        }
        if !recipe.isLight, let source = recipe.proteinSource {
            // Leftovers count too: they're eaten on their day.
            let sameSourceOn = plan.entries.compactMap { slot, entry -> Int? in
                guard slot != key, let other = recipes[entry.main.recipeKey], !other.isLight,
                      other.proteinSource == source else { return nil }
                return slot.day.rawValue
            }
            score += 0.15 * Double(sameSourceOn.count)
            if sameSourceOn.contains(where: { abs($0 - key.day.rawValue) <= 1 }) {
                score += 0.8
            }
        }
        return score
    }

    /// The foods of the week's other dishes, to favour recipes that reuse them.
    func foods(except key: MealSlotKey) -> Set<String> {
        var foods = Set<String>()
        for (slot, entry) in plan.entries where slot != key {
            foods.formUnion(recipes[entry.main.recipeKey]?.foodKeys ?? [])
        }
        return foods
    }

    /// The part of `recipe`'s foods that are already in `foods`.
    func share(of recipe: PlanRecipe, in foods: Set<String>) -> Double {
        guard !recipe.foodKeys.isEmpty else { return 0 }
        return Double(recipe.foodKeys.intersection(foods).count) / Double(recipe.foodKeys.count)
    }

    // MARK: Leftovers

    /// Makes every leftover point to an earlier meal that cooked the same recipe. A main dish whose meal
    /// changed is cooked where it's eaten instead, and so is a soup, which then starts a batch.
    mutating func repairLeftovers() {
        // The last meal that cooked each soup, so a meal that lost its batch joins the one cooked before it.
        var soupCookedAt: [String: MealSlotKey] = [:]
        for key in plan.entries.keys.sorted() {
            defer {
                if let soup = plan.entries[key]?.soup, soup.leftoverOf == nil {
                    soupCookedAt[soup.recipeKey] = key
                }
            }
            guard var entry = plan.entries[key] else { continue }
            if let source = entry.main.leftoverOf {
                let cooked = plan.entries[source]?.main
                if source >= key || cooked?.recipeKey != entry.main.recipeKey || cooked?.leftoverOf != nil {
                    entry.main.leftoverOf = nil
                }
            }
            if let soup = entry.soup {
                var isValidLeftover = false
                if let source = soup.leftoverOf {
                    let cooked = plan.entries[source]?.soup
                    isValidLeftover = source < key && cooked?.recipeKey == soup.recipeKey && cooked?.leftoverOf == nil
                }
                if !isValidLeftover {
                    // Cook it here, unless the same soup was cooked shortly before and has servings left.
                    entry.soup?.leftoverOf = nil
                    if let batch = soupCookedAt[soup.recipeKey], let recipe = recipes[soup.recipeKey],
                       key.day.rawValue - batch.day.rawValue <= recipe.fridgeDays,
                       plan.entries.filter({ $0.key != key && $0.value.soup?.leftoverOf == batch }).count + 1 < recipe.servings {
                        entry.soup?.leftoverOf = batch
                    }
                }
            }
            plan.entries[key] = entry
        }
    }

    /// The dinner of the day before, when what's left of it can be this lunch.
    func leftover(for key: MealSlotKey, status: SlotStatus) -> (recipeKey: String, cookedAt: MealSlotKey)? {
        guard key.meal == .lunch, let dayBefore = Weekday(rawValue: key.day.rawValue - 1) else { return nil }
        let dinner = MealSlotKey(day: dayBefore, meal: .dinner)
        guard let cooked = plan.entries[dinner]?.main, cooked.leftoverOf == nil,
              let recipe = recipes[cooked.recipeKey],
              canBeLeftover(recipe, for: status),
              !plan.entries.contains(where: { $0.key != key && $0.value.main.leftoverOf == dinner })
        else { return nil }
        return (recipe.key, dinner)
    }

    /// Whether `recipe` cooked for a dinner could also be the next day's lunch.
    func canLeaveLunch(_ recipe: PlanRecipe, after dinner: MealSlotKey) -> Bool {
        guard let nextDay = Weekday(rawValue: dinner.day.rawValue + 1),
              let status = statuses[nextDay]?[.lunch], status.isCookedAtHome,
              request.locked[MealSlotKey(day: nextDay, meal: .lunch)] == nil
        else { return false }
        return canBeLeftover(recipe, for: status)
    }

    /// Whether `recipe` makes more than one serving and keeps until the next day's lunch with `status`.
    func canBeLeftover(_ recipe: PlanRecipe, for status: SlotStatus) -> Bool {
        !recipe.isLight
            && recipe.category != .soup
            && recipe.servings >= 2
            && recipe.fridgeDays >= 1
            && recipe.mealTypes.contains(.lunch)
            && (status != .packed || recipe.isPackable)
    }

    // MARK: Settling a day

    /// Chooses the day's portions together and, while the day misses its targets, swaps a dish for one of
    /// the next best when that brings the day closer.
    mutating func settle(_ day: PlanDay) {
        let free = freeMeals(of: day)
        guard !free.isEmpty else { return }
        var (penalty, portions) = bestPortions(on: day, for: free)
        apply(portions, to: free)

        var rounds = 0
        while rounds < 3, !summary(of: day).isWithinTargets {
            rounds += 1
            var best: (penalty: Double, key: MealSlotKey, dish: Dish, portions: [Double])?
            for key in free {
                guard let current = plan.entries[key]?.main, let status = day.statuses[key.meal] else { continue }
                let alternatives = rankedDishes(for: key, status: status)
                    .filter { $0.recipeKey != current.recipeKey }
                    .prefix(6)
                for alternative in alternatives {
                    plan.entries[key]?.main = alternative
                    let (candidatePenalty, candidatePortions) = bestPortions(on: day, for: free)
                    if candidatePenalty < (best?.penalty ?? penalty) - 1e-9 {
                        best = (candidatePenalty, key, alternative, candidatePortions)
                    }
                }
                plan.entries[key]?.main = current
            }
            guard let best else { break }
            plan.entries[best.key]?.main = best.dish
            apply(best.portions, to: free)
            penalty = best.penalty
        }
    }

    /// The portions of the `free` meals that bring `day` closest to its targets, trying every combination.
    func bestPortions(on day: PlanDay, for free: [MealSlotKey]) -> (penalty: Double, portions: [Double]) {
        // What doesn't change: meals eaten out, soups and locked meals.
        var fixedEnergy = 0.0
        var fixedProtein = 0.0
        for meal in MealType.allCases {
            let key = MealSlotKey(day: day.day, meal: meal)
            if day.statuses[meal] == .eatingOut {
                fixedEnergy += day.eatingOut[meal]?.energyKcal ?? 0
                fixedProtein += day.eatingOut[meal]?.protein ?? 0
            }
            guard let entry = plan.entries[key] else { continue }
            var fixedDishes = [entry.soup].compactMap { $0 }
            if !free.contains(key) {
                fixedDishes.append(entry.main)
            }
            for dish in fixedDishes {
                guard let recipe = recipes[dish.recipeKey] else { continue }
                fixedEnergy += recipe.perServing.energyKcal * dish.portion
                fixedProtein += recipe.perServing.protein * dish.portion
            }
        }
        let dishes = free.map { key -> (energy: Double, protein: Double, target: Double) in
            let recipe = plan.entries[key].flatMap { recipes[$0.main.recipeKey] }
            return (recipe?.perServing.energyKcal ?? 0, recipe?.perServing.protein ?? 0, mainTargets[key]?.energyKcal ?? 0)
        }

        let options = MealPlanner.portions
        let combinations = dishes.reduce(1) { total, _ in total * options.count }
        let dayEnergy = max(request.targets.energyKcal, 1)
        var best = (penalty: Double.infinity, code: 0)
        for code in 0..<combinations {
            var rest = code
            var energy = fixedEnergy
            var protein = fixedProtein
            var spread = 0.0
            for dish in dishes {
                let portion = options[rest % options.count]
                rest /= options.count
                energy += dish.energy * portion
                protein += dish.protein * portion
                // Keep each meal near its share and portions near one serving.
                spread += abs(dish.energy * portion - dish.target) / dayEnergy + 0.02 * abs(portion - 1)
            }
            let penalty = dayPenalty(energy: energy, protein: protein) + spread
            if penalty < best.penalty - 1e-12 {
                best = (penalty, code)
            }
        }
        var rest = best.code
        let portions = dishes.map { _ -> Double in
            let portion = options[rest % options.count]
            rest /= options.count
            return portion
        }
        return (best.penalty, portions)
    }

    /// How far a day with this energy and protein is from its targets: missing them weighs much more than
    /// being off-centre within the range.
    func dayPenalty(energy: Double, protein: Double) -> Double {
        let targets = request.targets
        let range = targets.energyRange
        let dayEnergy = max(targets.energyKcal, 1)
        var penalty = 0.5 * abs(energy - targets.energyKcal) / dayEnergy
        if energy < range.lowerBound {
            penalty += 10 * (range.lowerBound - energy) / dayEnergy
        }
        if energy > range.upperBound {
            penalty += 10 * (energy - range.upperBound) / dayEnergy
        }
        if protein < targets.protein {
            penalty += 10 * (targets.protein - protein) / max(targets.protein, 1)
        }
        return penalty
    }

    mutating func apply(_ portions: [Double], to free: [MealSlotKey]) {
        for (key, portion) in zip(free, portions) {
            plan.entries[key]?.main.portion = portion
        }
    }

    func summary(of day: PlanDay) -> DaySummary {
        MealPlanner.summary(of: plan, on: day, targets: request.targets, recipes: recipes)
    }
}
