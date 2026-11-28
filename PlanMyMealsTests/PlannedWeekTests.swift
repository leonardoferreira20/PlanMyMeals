import Foundation
import Testing
@testable import PlanMyMeals

struct PlannedWeekTests {
    private let tuesdayLunch = MealSlotKey(day: .tuesday, meal: .lunch)

    private func week() -> PlannedWeek {
        var week = PlannedWeek(pattern: .standard, soupMeals: [.dinner])
        week.plan.entries[tuesdayLunch] = MealPlanEntry(main: Dish(recipeKey: "arroz-de-atum", portion: 1.5))
        week.locked = [tuesdayLunch]
        return week
    }

    @Test func aMealEatenOutLosesItsDishAndStopsBeingKept() {
        var week = week()

        week.setStatus(.eatingOut, at: tuesdayLunch)

        #expect(week.pattern.status(on: .tuesday, for: .lunch) == .eatingOut)
        #expect(week.plan.entries[tuesdayLunch] == nil)
        #expect(!week.locked.contains(tuesdayLunch))
    }

    @Test func aMealBackHomeLosesItsEstimate() {
        var week = week()
        week.setStatus(.eatingOut, at: tuesdayLunch)
        week.eatingOut[tuesdayLunch] = EatingOutEstimate(energyKcal: 900)

        week.setStatus(.home, at: tuesdayLunch)

        #expect(week.eatingOut[tuesdayLunch] == nil)
    }

    @Test func daysHaveOnlyTheMealsInUseAndTheWeeksEstimates() {
        var week = week()
        week.setStatus(.eatingOut, at: tuesdayLunch)
        week.eatingOut[tuesdayLunch] = EatingOutEstimate(energyKcal: 900)
        let usual: [MealType: MealTarget] = [.lunch: MealTarget(energyKcal: 700, protein: 50)]

        let days = week.planDays(distribution: .standard, usualEstimates: usual)

        #expect(days.count == 7)
        #expect(days[1].statuses.keys.sorted { $0.order < $1.order } == [.breakfast, .lunch, .snack, .dinner])
        // The energy was set for this week; the protein is the usual one.
        #expect(days[1].eatingOut[.lunch] == MealTarget(energyKcal: 900, protein: 50))
        #expect(days[2].eatingOut.isEmpty)
    }

    @Test func theRequestKeepsOnlyTheLockedMeals() {
        var week = week()
        let mondayDinner = MealSlotKey(day: .monday, meal: .dinner)
        week.plan.entries[mondayDinner] = MealPlanEntry(main: Dish(recipeKey: "chili-com-carne", portion: 1))

        let request = week.request(
            targets: NutritionTargets(energyKcal: 2000, protein: 140),
            distribution: .standard,
            recipes: [],
            preferences: PlanPreferences(),
            usualEstimates: [:]
        )

        #expect(Array(request.locked.keys) == [tuesdayLunch])
        #expect(request.soupMeals == [.dinner])
    }

    @Test func aWeekSurvivesJSON() throws {
        var week = week()
        week.eatingOut[MealSlotKey(day: .friday, meal: .dinner)] = EatingOutEstimate(energyKcal: 1000, protein: 40)
        week.plan.entries[MealSlotKey(day: .wednesday, meal: .lunch)] = MealPlanEntry(
            main: Dish(recipeKey: "arroz-de-atum", portion: 1.25, leftoverOf: MealSlotKey(day: .tuesday, meal: .dinner)),
            soup: Dish(recipeKey: "caldo-verde", portion: 1)
        )
        week.seed = 42

        let data = try JSONEncoder().encode(week)

        #expect(try JSONDecoder().decode(PlannedWeek.self, from: data) == week)
    }
}
