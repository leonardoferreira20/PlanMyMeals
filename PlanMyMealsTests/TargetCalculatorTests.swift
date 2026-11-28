import Testing
@testable import PlanMyMeals

struct TargetCalculatorTests {
    /// A man of 30 years, 180 cm and 80 kg, moderately active.
    private func man(goal: WeightGoal = .maintain) -> BodyProfile {
        BodyProfile(sex: .male, age: 30, heightCm: 180, weightKg: 80, activity: .moderate, goal: goal, proteinPerKg: 1.8)
    }

    @Test func basalRateFollowsMifflinStJeor() {
        // 10 × 80 + 6.25 × 180 − 5 × 30 + 5 and 10 × 60 + 6.25 × 165 − 5 × 30 − 161.
        #expect(TargetCalculator.basalKcal(sex: .male, age: 30, heightCm: 180, weightKg: 80) == 1780)
        #expect(TargetCalculator.basalKcal(sex: .female, age: 30, heightCm: 165, weightKg: 60) == 1320.25)
    }

    @Test func maintenanceIsTheBasalRateTimesTheActivityFactor() {
        let estimate = TargetCalculator.estimate(for: man())

        #expect(estimate.basalKcal == 1780)
        #expect(abs(estimate.maintenanceKcal - 2759) < 0.001)
        // 2759 kcal rounded to 10 kcal; 80 kg × 1.8 g.
        #expect(estimate.targets == NutritionTargets(energyKcal: 2760, energyTolerance: 0.05, protein: 144))
    }

    @Test(arguments: [(WeightGoal.lose, 2350.0), (.maintain, 2760), (.gain, 3030)])
    func theGoalAdjustsTheEnergy(goal: WeightGoal, energyKcal: Double) {
        // 2759 kcal × 0.85, × 1 and × 1.1, rounded to 10 kcal.
        #expect(TargetCalculator.estimate(for: man(goal: goal)).targets.energyKcal == energyKcal)
    }

    @Test func theToleranceIsKept() {
        #expect(TargetCalculator.estimate(for: man(), energyTolerance: 0.1).targets.energyTolerance == 0.1)
    }

    @Test func onlyAdultBodiesArePlausible() {
        var profile = man()
        #expect(profile.isPlausible)

        profile.age = 16
        #expect(!profile.isPlausible)

        profile.age = 30
        profile.heightCm = 18
        #expect(!profile.isPlausible)
    }

    @Test func theEnergyRangeFollowsTheTolerance() {
        let targets = NutritionTargets(energyKcal: 2000, energyTolerance: 0.05, protein: 120)

        #expect(targets.energyRange == 1900...2100)
    }

    @Test(arguments: [(2000.0, 120.0, true), (23_100, 145, false), (2000, 1450, false), (300, 50, false)])
    func typosInTheTargetsAreSpotted(energyKcal: Double, protein: Double, isPlausible: Bool) {
        #expect(NutritionTargets(energyKcal: energyKcal, protein: protein).isPlausible == isPlausible)
    }
}
