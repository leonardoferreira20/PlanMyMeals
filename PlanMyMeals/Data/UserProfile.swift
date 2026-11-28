import Foundation
import SwiftData

/// The person the app plans for: daily targets, the body data to calculate them and how they're shared
/// among meals. The store has only one (see `fetchOrCreate(in:)`).
@Model
final class UserProfile {
    // Daily targets, nil until set.
    var energyKcal: Double?
    /// Tolerance of the energy target, in percent.
    var energyTolerancePercent: Int = 5
    /// Minimum grams of protein a day.
    var protein: Double?

    // Body data for the assisted calculation, nil until filled in.
    /// Raw value of the `Sex`.
    var sexValue: String?
    var birthYear: Int?
    var heightCm: Double?
    var weightKg: Double?
    /// Raw value of the `ActivityLevel`.
    var activityValue: String = ActivityLevel.moderate.rawValue
    /// Raw value of the `WeightGoal`.
    var goalValue: String = WeightGoal.maintain.rawValue
    var proteinPerKg: Double = 1.8

    // Share of the day for each meal, in percent (`MealDistribution.standard` by default).
    var breakfastPercent: Int = 25
    var lunchPercent: Int = 35
    var snackPercent: Int = 10
    var dinnerPercent: Int = 30
    var supperPercent: Int = 0

    // Preferences for the meal planner (`PlanPreferences`).
    /// Keys of the foods whose recipes are left out of the plan.
    var excludedFoodKeys: [String] = []
    var maxPrepMinutesOnWeekdays: Int = 30
    var maxPrepMinutesOnWeekends: Int = 30

    init() {}
}

extension UserProfile {
    /// The profile of the store, created the first time it's needed.
    @discardableResult
    static func fetchOrCreate(in context: ModelContext) throws -> UserProfile {
        if let profile = try context.fetch(FetchDescriptor<UserProfile>()).first {
            return profile
        }
        let profile = UserProfile()
        context.insert(profile)
        try context.save()
        return profile
    }

    var planPreferences: PlanPreferences {
        PlanPreferences(
            excludedFoodKeys: Set(excludedFoodKeys),
            maxPrepMinutesOnWeekdays: maxPrepMinutesOnWeekdays,
            maxPrepMinutesOnWeekends: maxPrepMinutesOnWeekends
        )
    }

    /// Adds `foodKey` to the excluded foods or takes it out.
    func setExcluded(_ isExcluded: Bool, foodKey: String) {
        var keys = Set(excludedFoodKeys)
        if isExcluded {
            keys.insert(foodKey)
        } else {
            keys.remove(foodKey)
        }
        excludedFoodKeys = keys.sorted()
    }

    /// The daily targets, or nil while energy or protein isn't set.
    var targets: NutritionTargets? {
        guard let energyKcal, energyKcal > 0, let protein, protein > 0 else { return nil }
        return NutritionTargets(
            energyKcal: energyKcal,
            energyTolerance: Double(energyTolerancePercent) / 100,
            protein: protein
        )
    }

    func apply(_ targets: NutritionTargets) {
        energyKcal = targets.energyKcal
        energyTolerancePercent = Int((targets.energyTolerance * 100).rounded())
        protein = targets.protein
    }

    var sex: Sex? {
        get { sexValue.flatMap(Sex.init(rawValue:)) }
        set { sexValue = newValue?.rawValue }
    }

    var activity: ActivityLevel {
        get { ActivityLevel(rawValue: activityValue) ?? .moderate }
        set { activityValue = newValue.rawValue }
    }

    var goal: WeightGoal {
        get { WeightGoal(rawValue: goalValue) ?? .maintain }
        set { goalValue = newValue.rawValue }
    }

    /// The body data in `year`, or nil while something the calculation needs is missing.
    func bodyProfile(inYear year: Int) -> BodyProfile? {
        guard let sex, let birthYear, let heightCm, let weightKg else { return nil }
        return BodyProfile(
            sex: sex,
            age: year - birthYear,
            heightCm: heightCm,
            weightKg: weightKg,
            activity: activity,
            goal: goal,
            proteinPerKg: proteinPerKg
        )
    }

    var distribution: MealDistribution {
        get {
            MealDistribution(percentages: Dictionary(uniqueKeysWithValues: MealType.allCases.map {
                ($0, self[keyPath: Self.percentKeyPath(for: $0)])
            }))
        }
        set {
            for meal in MealType.allCases {
                self[keyPath: Self.percentKeyPath(for: meal)] = newValue.percentage(of: meal)
            }
        }
    }

    /// Where the percentage of `meal` is stored.
    static func percentKeyPath(for meal: MealType) -> ReferenceWritableKeyPath<UserProfile, Int> {
        switch meal {
        case .breakfast: \.breakfastPercent
        case .lunch: \.lunchPercent
        case .snack: \.snackPercent
        case .dinner: \.dinnerPercent
        case .supper: \.supperPercent
        }
    }
}
