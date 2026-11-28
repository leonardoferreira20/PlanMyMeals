import Testing
@testable import PlanMyMeals

/// The planner with the bundled recipe library and the proposed week template.
struct MealPlannerTests {
    private let library: [PlanRecipe]
    private let recipes: [String: PlanRecipe]

    init() throws {
        library = try PlanFixtures.libraryRecipes()
        recipes = Dictionary(library.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private func request(
        targets: NutritionTargets = NutritionTargets(energyKcal: 2200, protein: 145),
        days: [PlanDay] = PlanFixtures.week(),
        soupMeals: Set<MealType> = [.dinner],
        seed: UInt64 = 1
    ) -> PlanRequest {
        PlanRequest(
            days: days,
            targets: targets,
            distribution: .standard,
            soupMeals: soupMeals,
            recipes: library,
            seed: seed
        )
    }

    @Test func everyMealCookedAtHomeGetsADish() {
        var days = PlanFixtures.week()
        days[1].statuses[.lunch] = .eatingOut
        days[2].statuses[.snack] = .skipped

        let plan = MealPlanner.plan(request(days: days))

        for day in days {
            for (meal, status) in day.statuses {
                let entry = plan.entries[MealSlotKey(day: day.day, meal: meal)]
                #expect((entry != nil) == status.isCookedAtHome, "\(day.day) \(meal)")
            }
        }
    }

    @Test(arguments: [(2200.0, 145.0), (1800, 120), (2600, 170), (1600, 100)])
    func everyDayHitsTheTargets(energyKcal: Double, protein: Double) {
        let request = request(targets: NutritionTargets(energyKcal: energyKcal, protein: protein))

        let plan = MealPlanner.plan(request)

        for day in request.days {
            let summary = MealPlanner.summary(of: plan, on: day, request: request)
            #expect(summary.isWithinTargets, "\(day.day): \(summary.energyKcal) kcal, \(summary.protein) g")
        }
    }

    @Test func dishesAreCookedOnceAWeekAndNeverOnTheNextDay() {
        let plan = MealPlanner.plan(request())

        var cookedOn: [String: [Int]] = [:]
        for (key, entry) in plan.entries where entry.main.leftoverOf == nil {
            cookedOn[entry.main.recipeKey, default: []].append(key.day.rawValue)
        }
        for (recipeKey, days) in cookedOn {
            let isLight = recipes[recipeKey]?.isLight ?? false
            #expect(days.count <= (isLight ? 2 : 1), "\(recipeKey) on \(days)")
            if !isLight {
                #expect(!days.contains { day in days.contains(day + 1) }, "\(recipeKey) on \(days)")
            }
        }
    }

    @Test func dishesChangeTheirProteinSourceFromOneDayToTheNext() {
        let plan = MealPlanner.plan(request())

        for (key, entry) in plan.entries where entry.main.leftoverOf == nil {
            guard let recipe = recipes[entry.main.recipeKey], !recipe.isLight, let source = recipe.proteinSource else { continue }
            // Leftovers of this dish come later, so the same day and the day before must use other sources.
            for (otherKey, other) in plan.entries where otherKey != key && (key.day.rawValue - 1...key.day.rawValue).contains(otherKey.day.rawValue) {
                guard let otherRecipe = recipes[other.main.recipeKey], !otherRecipe.isLight else { continue }
                #expect(otherRecipe.proteinSource != source, "\(recipe.key) at \(key) after \(otherRecipe.key) at \(otherKey)")
            }
        }
    }

    @Test func packedMealsOnlyGetRecipesThatTravel() {
        let request = request()

        let plan = MealPlanner.plan(request)

        for day in request.days {
            for (meal, status) in day.statuses where status == .packed {
                let entry = plan.entries[MealSlotKey(day: day.day, meal: meal)]
                #expect(entry.flatMap { recipes[$0.main.recipeKey]?.isPackable } == true, "\(day.day) \(meal)")
            }
        }
    }

    @Test func dinnersLeaveTheNextDaysLunch() {
        let plan = MealPlanner.plan(request())

        // In the proposed week, the lunches from Tuesday to Friday go in the lunch box after a dinner at home.
        let fromLeftovers = [Weekday.tuesday, .wednesday, .thursday, .friday].filter { day in
            let dinnerBefore = MealSlotKey(day: Weekday(rawValue: day.rawValue - 1)!, meal: .dinner)
            return plan.entries[MealSlotKey(day: day, meal: .lunch)]?.main.leftoverOf == dinnerBefore
        }
        #expect(fromLeftovers.count >= 3, "\(fromLeftovers)")
    }

    @Test func soupsComeInBatchesThatKeep() throws {
        let request = request(soupMeals: [.lunch, .dinner])

        let plan = MealPlanner.plan(request)

        var servingsByBatch: [MealSlotKey: Int] = [:]
        for day in request.days {
            for meal in [MealType.lunch, .dinner] where day.statuses[meal]?.isCookedAtHome == true {
                let key = MealSlotKey(day: day.day, meal: meal)
                let soup = try #require(plan.entries[key]?.soup, "\(key)")
                let recipe = try #require(recipes[soup.recipeKey])
                #expect(recipe.category == .soup)
                let cookedAt = soup.leftoverOf ?? key
                #expect(plan.entries[cookedAt]?.soup?.recipeKey == soup.recipeKey)
                #expect(key.day.rawValue - cookedAt.day.rawValue <= recipe.fridgeDays)
                servingsByBatch[cookedAt, default: 0] += 1
            }
        }
        for (cookedAt, servings) in servingsByBatch {
            let recipe = try #require(plan.entries[cookedAt]?.soup.flatMap { recipes[$0.recipeKey] })
            #expect(servings <= recipe.servings)
        }
    }

    @Test func portionsAreBetweenHalfAndDouble() {
        let plan = MealPlanner.plan(request())

        for entry in plan.entries.values {
            #expect(MealPlanner.portions.contains(entry.main.portion))
        }
    }

    @Test func theSameSeedGivesTheSamePlan() {
        #expect(MealPlanner.plan(request(seed: 7)) == MealPlanner.plan(request(seed: 7)))
        #expect(MealPlanner.plan(request(seed: 7)) != MealPlanner.plan(request(seed: 8)))
    }

    @Test func lockedMealsAreKept() {
        let key = MealSlotKey(day: .wednesday, meal: .dinner)
        let locked = MealPlanEntry(main: Dish(recipeKey: "bitoque-leve", portion: 1.5))
        var request = request()
        request.locked = [key: locked]

        let plan = MealPlanner.plan(request)

        #expect(plan.entries[key] == locked)
    }

    @Test func excludedFoodsAndLongRecipesAreLeftOut() {
        var request = request()
        request.preferences = PlanPreferences(excludedFoodKeys: ["ovo"], maxPrepMinutesOnWeekdays: 20, maxPrepMinutesOnWeekends: 20)

        let plan = MealPlanner.plan(request)

        #expect(plan.entries.count == 28)
        for entry in plan.entries.values {
            let recipe = recipes[entry.main.recipeKey]
            #expect(recipe?.foodKeys.contains("ovo") == false, "\(entry.main.recipeKey)")
            if entry.main.leftoverOf == nil {
                #expect((recipe?.prepMinutes ?? 0) <= 20, "\(entry.main.recipeKey)")
            }
        }
    }
}
