import Foundation
import SwiftData

/// The usual week (CLAUDE.md, 4.2): where each meal is eaten, when there's soup and what the meals eaten
/// out are assumed to add. The store has only one; each planned week will start as a copy of it.
@Model
final class WeekTemplate {
    /// `SlotStatus` raw values, as `WeekPattern.rawValues` gives them.
    var slotValues: [String] = []
    var soupAtLunch: Bool = false
    var soupAtDinner: Bool = true

    // Estimates set by hand for meals eaten out; nil counts the meal as its share of the targets.
    var breakfastOutKcal: Double?
    var breakfastOutProtein: Double?
    var lunchOutKcal: Double?
    var lunchOutProtein: Double?
    var snackOutKcal: Double?
    var snackOutProtein: Double?
    var dinnerOutKcal: Double?
    var dinnerOutProtein: Double?
    var supperOutKcal: Double?
    var supperOutProtein: Double?

    init() {
        slotValues = WeekPattern.standard.rawValues
    }
}

extension WeekTemplate {
    /// The week template of the store, created the first time it's needed.
    @discardableResult
    static func fetchOrCreate(in context: ModelContext) throws -> WeekTemplate {
        if let template = try context.fetch(FetchDescriptor<WeekTemplate>()).first {
            return template
        }
        let template = WeekTemplate()
        context.insert(template)
        try context.save()
        return template
    }

    var pattern: WeekPattern {
        get { WeekPattern(rawValues: slotValues) }
        set { slotValues = newValue.rawValues }
    }

    func setStatus(_ status: SlotStatus, on day: Weekday, for meal: MealType) {
        var pattern = self.pattern
        pattern.setStatus(status, on: day, for: meal)
        self.pattern = pattern
    }

    /// The meals that start with soup.
    var soupMeals: Set<MealType> {
        var meals: Set<MealType> = []
        if soupAtLunch {
            meals.insert(.lunch)
        }
        if soupAtDinner {
            meals.insert(.dinner)
        }
        return meals
    }

    /// The usual estimate of every meal eaten out, given the targets and their distribution.
    func eatingOutEstimates(targets: NutritionTargets, distribution: MealDistribution) -> [MealType: MealTarget] {
        Dictionary(uniqueKeysWithValues: MealType.allCases.map {
            ($0, eatingOutEstimate(for: $0, targets: targets, distribution: distribution))
        })
    }

    /// What `meal` eaten out is assumed to add: the values set by hand, or else its share of `targets`.
    func eatingOutEstimate(for meal: MealType, targets: NutritionTargets, distribution: MealDistribution) -> MealTarget {
        distribution.eatingOutEstimate(
            for: meal,
            of: targets,
            energyKcal: self[keyPath: Self.eatingOutKcalKeyPath(for: meal)],
            protein: self[keyPath: Self.eatingOutProteinKeyPath(for: meal)]
        )
    }

    /// Where the energy set by hand for `meal` eaten out is stored.
    static func eatingOutKcalKeyPath(for meal: MealType) -> ReferenceWritableKeyPath<WeekTemplate, Double?> {
        switch meal {
        case .breakfast: \.breakfastOutKcal
        case .lunch: \.lunchOutKcal
        case .snack: \.snackOutKcal
        case .dinner: \.dinnerOutKcal
        case .supper: \.supperOutKcal
        }
    }

    /// Where the protein set by hand for `meal` eaten out is stored.
    static func eatingOutProteinKeyPath(for meal: MealType) -> ReferenceWritableKeyPath<WeekTemplate, Double?> {
        switch meal {
        case .breakfast: \.breakfastOutProtein
        case .lunch: \.lunchOutProtein
        case .snack: \.snackOutProtein
        case .dinner: \.dinnerOutProtein
        case .supper: \.supperOutProtein
        }
    }
}
