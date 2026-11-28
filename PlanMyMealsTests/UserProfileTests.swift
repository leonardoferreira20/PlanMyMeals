import SwiftData
import Testing
@testable import PlanMyMeals

@MainActor
struct UserProfileTests {
    private let container: ModelContainer

    init() throws {
        container = try ModelContainer(for: UserProfile.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    @Test func thereIsOnlyOneProfile() throws {
        let first = try UserProfile.fetchOrCreate(in: container.mainContext)
        let second = try UserProfile.fetchOrCreate(in: container.mainContext)

        #expect(first === second)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<UserProfile>()) == 1)
    }

    @Test func aNewProfileHasNoTargetsYet() {
        let profile = UserProfile()

        #expect(profile.targets == nil)
        #expect(profile.bodyProfile(inYear: 2026) == nil)
        #expect(profile.distribution == .standard)
    }

    @Test func targetsNeedEnergyAndProtein() {
        let profile = UserProfile()
        profile.energyKcal = 2000
        #expect(profile.targets == nil)

        profile.protein = 140
        #expect(profile.targets == NutritionTargets(energyKcal: 2000, energyTolerance: 0.05, protein: 140))
    }

    @Test func appliedTargetsAreKept() {
        let profile = UserProfile()

        profile.apply(NutritionTargets(energyKcal: 2200, energyTolerance: 0.1, protein: 150))

        #expect(profile.targets == NutritionTargets(energyKcal: 2200, energyTolerance: 0.1, protein: 150))
        #expect(profile.energyTolerancePercent == 10)
    }

    @Test func theAgeComesFromTheBirthYear() throws {
        let profile = UserProfile()
        profile.sex = .female
        profile.birthYear = 1990
        profile.heightCm = 165
        profile.weightKg = 60

        let body = try #require(profile.bodyProfile(inYear: 2026))

        #expect(body.age == 36)
        #expect(body.activity == .moderate)
        #expect(body.goal == .maintain)
        #expect(body.proteinPerKg == 1.8)
    }

    @Test func theDistributionIsStoredMealByMeal() {
        let profile = UserProfile()

        profile.distribution = MealDistribution(percentages: [.breakfast: 20, .lunch: 40, .dinner: 40])

        #expect(profile.breakfastPercent == 20)
        #expect(profile.snackPercent == 0)
        #expect(profile.distribution.percentage(of: .lunch) == 40)
        #expect(profile.distribution.total == 100)
    }
}
