import Foundation
import SwiftData
import Testing
@testable import PlanMyMeals

/// The plan screen with the bundled library in an in-memory store.
@MainActor
struct PlanScreenModelTests {
    private let container: ModelContainer
    private let model: PlanScreenModel
    private let tuesdayLunch = MealSlotKey(day: .tuesday, meal: .lunch)

    init() throws {
        container = try ModelContainer(
            for: Food.self, Recipe.self, RecipeIngredient.self, UserProfile.self, WeekTemplate.self, Week.self, Supermarket.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        try FoodSeedImporter.importBundledFoods(into: context)
        try RecipeSeedImporter.importBundledRecipes(into: context)
        try UserProfile.fetchOrCreate(in: context).apply(NutritionTargets(energyKcal: 2200, protein: 145))
        try WeekTemplate.fetchOrCreate(in: context)
        model = PlanScreenModel(context: context)
    }

    private func storedWeek() throws -> PlannedWeek? {
        try container.mainContext.fetch(FetchDescriptor<Week>()).first?.state
    }

    @Test func recipesAreReadyForThePlanner() {
        #expect(model.recipes.count == 54)
        #expect(model.recipes["frango-grelhado-arroz-brocolos"]?.proteinSource == "peito-frango")
        #expect(model.recipes["sal"] == nil)
    }

    @Test func generatingPlansEveryMealAtHomeAndStoresTheWeek() throws {
        model.generate()

        let week = try #require(model.week)
        #expect(week.plan.entries.count == 28)
        #expect(try storedWeek() == week)
        for day in Weekday.allCases {
            #expect(model.summary(on: day)?.isWithinTargets == true, "\(day)")
        }
    }

    @Test func aLunchOutHasNoDishAndCountsItsEstimate() throws {
        model.generate()

        model.setStatus(.eatingOut, at: tuesdayLunch)
        model.setEstimate(EatingOutEstimate(energyKcal: 900, protein: 40), at: tuesdayLunch)

        #expect(model.entry(at: tuesdayLunch) == nil)
        #expect(model.estimate(at: tuesdayLunch) == MealTarget(energyKcal: 900, protein: 40))
        #expect(model.summary(on: .tuesday)?.isWithinTargets == true)
        #expect(try storedWeek()?.eatingOut[tuesdayLunch] == EatingOutEstimate(energyKcal: 900, protein: 40))
    }

    @Test func aDishChosenByHandIsKeptWhenPlanningAgain() throws {
        model.generate()
        let wednesdayDinner = MealSlotKey(day: .wednesday, meal: .dinner)
        let dish = try #require(model.alternatives(at: wednesdayDinner).first { $0.recipeKey == "bitoque-leve" })

        model.replace(at: wednesdayDinner, with: dish)
        model.regenerate()

        #expect(model.isLocked(wednesdayDinner))
        #expect(model.entry(at: wednesdayDinner)?.main.recipeKey == "bitoque-leve")
    }

    @Test func theShoppingListComesFromThePlanAndRemembersWhatWasBought() throws {
        model.generate()

        let lines = model.shoppingLines
        #expect(lines.count > 20)
        // Every food the plan cooks with is on the list, packed foods with whole packages.
        for line in lines where !line.isToTasteOnly {
            #expect(line.grams > 0)
            if line.food.package != nil {
                #expect((line.packages ?? 0) >= 1, "\(line.food.key)")
            }
        }
        let first = try #require(lines.first)

        model.setBought(true, foodKey: first.food.key)
        model.addExtra(named: "Detergente")

        #expect(model.isBought(first.food.key))
        #expect(try storedWeek()?.shopping?.extras.map(\.name) == ["Detergente"])
    }

    @Test func theUsualSupermarketsAreChosen() throws {
        try Supermarket.insertDefaults(into: container.mainContext)
        model.refresh()

        #expect(model.stores.map(\.name) == ["Continente", "Pingo Doce"])
    }

    @Test func otherWeeksStartUnplanned() {
        model.generate()

        model.showWeek(byAdding: 1)

        #expect(model.week == nil)
        #expect(model.weekOffset == 1)
    }
}
