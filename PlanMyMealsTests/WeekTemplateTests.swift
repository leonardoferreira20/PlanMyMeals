import SwiftData
import Testing
@testable import PlanMyMeals

@MainActor
struct WeekTemplateTests {
    private let container: ModelContainer

    init() throws {
        container = try ModelContainer(for: WeekTemplate.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    @Test func thereIsOnlyOneTemplate() throws {
        let first = try WeekTemplate.fetchOrCreate(in: container.mainContext)
        let second = try WeekTemplate.fetchOrCreate(in: container.mainContext)

        #expect(first === second)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<WeekTemplate>()) == 1)
    }

    @Test func aNewTemplateStartsFromTheProposal() {
        let template = WeekTemplate()

        #expect(template.pattern == .standard)
        #expect(template.soupAtDinner)
        #expect(!template.soupAtLunch)
    }

    @Test func changedMealsAreStored() {
        let template = WeekTemplate()

        template.setStatus(.eatingOut, on: .friday, for: .dinner)

        #expect(WeekPattern(rawValues: template.slotValues).status(on: .friday, for: .dinner) == .eatingOut)
        #expect(template.pattern.status(on: .thursday, for: .dinner) == .home)
    }

    @Test func estimatesSetByHandReplaceTheShare() {
        let template = WeekTemplate()
        let targets = NutritionTargets(energyKcal: 2000, protein: 150)
        #expect(template.eatingOutEstimate(for: .lunch, targets: targets, distribution: .standard) == MealTarget(energyKcal: 700, protein: 52.5))

        template.lunchOutKcal = 900

        #expect(template.eatingOutEstimate(for: .lunch, targets: targets, distribution: .standard) == MealTarget(energyKcal: 900, protein: 52.5))
    }
}
