import Foundation
import SwiftData

/// A copy of everything I entered in the app, as one JSON file (CLAUDE.md, 10): targets and profile, the
/// week template, supermarkets, my own recipes (in the library's recipe format) and the planned weeks.
/// The food base and the library recipes aren't in it: they come with the app.
nonisolated struct Backup: Codable, Equatable, Sendable {
    static let formatName = "planmymeals-backup"
    static let currentVersion = 1

    var format = Backup.formatName
    var version = Backup.currentVersion
    var exportedAt: Date
    var profile: ProfileBackup
    var weekTemplate: WeekTemplateBackup
    var supermarkets: [SupermarketBackup]
    var recipes: [RecipeSeed]
    var weeks: [WeekBackup]

    enum ReadError: Error, Equatable {
        /// Not a backup of this app.
        case notABackup
        /// Made by a newer version of the app.
        case newerVersion(Int)
    }

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }

    static func decode(from data: Data) throws -> Backup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        struct Header: Decodable {
            var format: String?
            var version: Int?
        }
        let header = try? decoder.decode(Header.self, from: data)
        guard header?.format == formatName, let version = header?.version else {
            throw ReadError.notABackup
        }
        guard version <= currentVersion else {
            throw ReadError.newerVersion(version)
        }
        return try decoder.decode(Backup.self, from: data)
    }
}

nonisolated struct ProfileBackup: Codable, Equatable, Sendable {
    var energyKcal: Double?
    var energyTolerancePercent: Int
    var protein: Double?
    var sex: String?
    var birthYear: Int?
    var heightCm: Double?
    var weightKg: Double?
    var activity: String
    var goal: String
    var proteinPerKg: Double
    /// Percent of the day for each meal, by `MealType` raw value.
    var mealPercentages: [String: Int]
    var excludedFoodKeys: [String]
    var maxPrepMinutesOnWeekdays: Int
    var maxPrepMinutesOnWeekends: Int
}

nonisolated struct WeekTemplateBackup: Codable, Equatable, Sendable {
    var pattern: WeekPattern
    var soupAtLunch: Bool
    var soupAtDinner: Bool
    /// Estimates set by hand for meals eaten out, by `MealType` raw value.
    var eatingOut: [String: EatingOutEstimate]
}

nonisolated struct SupermarketBackup: Codable, Equatable, Sendable {
    var key: String
    var name: String
    var isSelected: Bool
    /// `StoreSection` raw values bought here.
    var sections: [String]
}

nonisolated struct WeekBackup: Codable, Equatable, Sendable {
    /// Monday of the week.
    var startDate: Date
    var week: PlannedWeek
}

/// What a restore did, to tell me.
struct RestoreSummary: Equatable {
    var recipes = 0
    var weeks = 0
    /// Ingredients left out of my recipes because their food isn't in the food base any more.
    var missingFoods: [String] = []
}

/// Makes backups of the store and restores them.
enum BackupService {
    static func makeBackup(of context: ModelContext, now: Date = .now) throws -> Backup {
        let profile = try UserProfile.fetchOrCreate(in: context)
        let template = try WeekTemplate.fetchOrCreate(in: context)
        let supermarkets = try context.fetch(FetchDescriptor<Supermarket>(sortBy: [SortDescriptor(\.sortIndex)]))
        let recipes = try context.fetch(FetchDescriptor<Recipe>(predicate: #Predicate { !$0.isLibrary }, sortBy: [SortDescriptor(\.name)]))
        let weeks = try context.fetch(FetchDescriptor<Week>(sortBy: [SortDescriptor(\.startDate)]))

        var eatingOut: [String: EatingOutEstimate] = [:]
        for meal in MealType.allCases {
            let estimate = EatingOutEstimate(
                energyKcal: template[keyPath: WeekTemplate.eatingOutKcalKeyPath(for: meal)],
                protein: template[keyPath: WeekTemplate.eatingOutProteinKeyPath(for: meal)]
            )
            if estimate.energyKcal != nil || estimate.protein != nil {
                eatingOut[meal.rawValue] = estimate
            }
        }

        return Backup(
            exportedAt: now,
            profile: ProfileBackup(
                energyKcal: profile.energyKcal,
                energyTolerancePercent: profile.energyTolerancePercent,
                protein: profile.protein,
                sex: profile.sexValue,
                birthYear: profile.birthYear,
                heightCm: profile.heightCm,
                weightKg: profile.weightKg,
                activity: profile.activityValue,
                goal: profile.goalValue,
                proteinPerKg: profile.proteinPerKg,
                mealPercentages: Dictionary(uniqueKeysWithValues: MealType.allCases.map {
                    ($0.rawValue, profile.distribution.percentage(of: $0))
                }),
                excludedFoodKeys: profile.excludedFoodKeys,
                maxPrepMinutesOnWeekdays: profile.maxPrepMinutesOnWeekdays,
                maxPrepMinutesOnWeekends: profile.maxPrepMinutesOnWeekends
            ),
            weekTemplate: WeekTemplateBackup(
                pattern: template.pattern,
                soupAtLunch: template.soupAtLunch,
                soupAtDinner: template.soupAtDinner,
                eatingOut: eatingOut
            ),
            supermarkets: supermarkets.map {
                SupermarketBackup(key: $0.key, name: $0.name, isSelected: $0.isSelected, sections: $0.sectionValues)
            },
            recipes: recipes.map(\.seed),
            weeks: weeks.compactMap { week in
                week.state.map { WeekBackup(startDate: week.startDate, week: $0) }
            }
        )
    }

    /// Replaces my data with `backup`: profile, week template, supermarkets, my recipes and planned weeks.
    /// The food base and the library recipes stay as they are.
    @discardableResult
    static func restore(_ backup: Backup, into context: ModelContext) throws -> RestoreSummary {
        var summary = RestoreSummary()

        let profile = try UserProfile.fetchOrCreate(in: context)
        let saved = backup.profile
        profile.energyKcal = saved.energyKcal
        profile.energyTolerancePercent = saved.energyTolerancePercent
        profile.protein = saved.protein
        profile.sexValue = saved.sex
        profile.birthYear = saved.birthYear
        profile.heightCm = saved.heightCm
        profile.weightKg = saved.weightKg
        profile.activityValue = saved.activity
        profile.goalValue = saved.goal
        profile.proteinPerKg = saved.proteinPerKg
        profile.distribution = MealDistribution(percentages: Dictionary(uniqueKeysWithValues: MealType.allCases.map {
            ($0, saved.mealPercentages[$0.rawValue] ?? 0)
        }))
        profile.excludedFoodKeys = saved.excludedFoodKeys
        profile.maxPrepMinutesOnWeekdays = saved.maxPrepMinutesOnWeekdays
        profile.maxPrepMinutesOnWeekends = saved.maxPrepMinutesOnWeekends

        let template = try WeekTemplate.fetchOrCreate(in: context)
        template.pattern = backup.weekTemplate.pattern
        template.soupAtLunch = backup.weekTemplate.soupAtLunch
        template.soupAtDinner = backup.weekTemplate.soupAtDinner
        for meal in MealType.allCases {
            let estimate = backup.weekTemplate.eatingOut[meal.rawValue]
            template[keyPath: WeekTemplate.eatingOutKcalKeyPath(for: meal)] = estimate?.energyKcal
            template[keyPath: WeekTemplate.eatingOutProteinKeyPath(for: meal)] = estimate?.protein
        }

        var stores: [String: Supermarket] = [:]
        for store in try context.fetch(FetchDescriptor<Supermarket>()) where stores[store.key] == nil {
            stores[store.key] = store
        }
        for (index, saved) in backup.supermarkets.enumerated() {
            let store = stores[saved.key] ?? {
                let store = Supermarket(key: saved.key, name: saved.name, isSelected: false, sortIndex: index)
                context.insert(store)
                return store
            }()
            store.isSelected = saved.isSelected
            store.sectionValues = saved.sections
        }

        // My recipes: the backup's replace the ones in the app.
        for recipe in try context.fetch(FetchDescriptor<Recipe>(predicate: #Predicate { !$0.isLibrary })) {
            context.delete(recipe)
        }
        var foods: [String: Food] = [:]
        for food in try context.fetch(FetchDescriptor<Food>()) where foods[food.key] == nil {
            foods[food.key] = food
        }
        var missing = Set<String>()
        for seed in backup.recipes {
            let recipe = Recipe(key: seed.key, name: seed.name, servings: seed.servings)
            context.insert(recipe)
            recipe.update(from: seed, foods: foods, context: context, isLibrary: false)
            missing.formUnion(seed.ingredients.map(\.food).filter { foods[$0] == nil })
            summary.recipes += 1
        }
        summary.missingFoods = missing.sorted()

        for week in try context.fetch(FetchDescriptor<Week>()) {
            context.delete(week)
        }
        for saved in backup.weeks {
            context.insert(Week(startDate: saved.startDate, state: saved.week))
            summary.weeks += 1
        }

        try context.save()
        return summary
    }
}
