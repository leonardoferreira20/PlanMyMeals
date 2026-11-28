import Foundation
import SwiftData
import Testing
@testable import PlanMyMeals

@MainActor
struct BackupTests {
    /// A fresh app store, with the food base, the library and the defaults.
    private static func store() throws -> ModelContainer {
        let container = try ModelContainer(
            for: Food.self, Recipe.self, RecipeIngredient.self, UserProfile.self, WeekTemplate.self, Week.self, Supermarket.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        try FoodSeedImporter.importBundledFoods(into: context)
        try RecipeSeedImporter.importBundledRecipes(into: context)
        try UserProfile.fetchOrCreate(in: context)
        try WeekTemplate.fetchOrCreate(in: context)
        try Supermarket.insertDefaults(into: context)
        return container
    }

    /// A store with my targets, a changed week template, a recipe of mine and a planned week.
    private static func storeWithMyData() throws -> ModelContainer {
        let container = try store()
        let context = container.mainContext
        let profile = try UserProfile.fetchOrCreate(in: context)
        profile.apply(NutritionTargets(energyKcal: 2200, protein: 145))
        profile.birthYear = 1990
        profile.excludedFoodKeys = ["camarao"]
        profile.distribution = MealDistribution(percentages: [.breakfast: 20, .lunch: 40, .dinner: 40])
        let template = try WeekTemplate.fetchOrCreate(in: context)
        template.setStatus(.eatingOut, on: .tuesday, for: .lunch)
        template.lunchOutKcal = 900
        template.soupAtLunch = true
        let stores = try context.fetch(FetchDescriptor<Supermarket>())
        stores.first { $0.key == "lidl" }?.isSelected = true

        var draft = RecipeDraft()
        draft.name = "Os meus ovos"
        draft.mealTypes = [.breakfast]
        draft.addIngredient(foodKey: "ovo", amount: 3, unit: .piece)
        draft.addIngredient(foodKey: "sal", unit: .toTaste)
        draft.addStep("Mexe os ovos.")
        try Recipe.save(draft, into: nil, context: context)

        let model = PlanScreenModel(context: context, today: Date(timeIntervalSinceReferenceDate: 816_000_000))
        model.generate()
        model.setBought(true, foodKey: "ovo")
        try context.save()
        return container
    }

    @Test func aBackupSurvivesJSON() throws {
        // The container has to outlive its context.
        let source = try Self.storeWithMyData()
        let backup = try BackupService.makeBackup(of: source.mainContext, now: Date(timeIntervalSince1970: 1_800_000_000))

        let data = try backup.encoded()

        #expect(try Backup.decode(from: data) == backup)
        #expect(backup.recipes.map(\.name) == ["Os meus ovos"])
        #expect(backup.weeks.count == 1)
        #expect(backup.weeks.first?.week.shopping?.bought == ["ovo"])
    }

    @Test func restoringBringsBackMyDataIntoAnotherApp() throws {
        let source = try Self.storeWithMyData()
        let original = try BackupService.makeBackup(of: source.mainContext)
        let target = try Self.store()
        let context = target.mainContext

        let summary = try BackupService.restore(Backup.decode(from: original.encoded()), into: context)

        #expect(summary == RestoreSummary(recipes: 1, weeks: 1, missingFoods: []))
        let profile = try UserProfile.fetchOrCreate(in: context)
        #expect(profile.targets == NutritionTargets(energyKcal: 2200, protein: 145))
        #expect(profile.birthYear == 1990)
        #expect(profile.excludedFoodKeys == ["camarao"])
        #expect(profile.distribution.percentage(of: .snack) == 0)
        let template = try WeekTemplate.fetchOrCreate(in: context)
        #expect(template.pattern.status(on: .tuesday, for: .lunch) == .eatingOut)
        #expect(template.lunchOutKcal == 900)
        #expect(template.soupAtLunch)
        let selected = try context.fetch(FetchDescriptor<Supermarket>()).filter(\.isSelected).map(\.key).sorted()
        #expect(selected == ["continente", "lidl", "pingo-doce"])
        let mine = try context.fetch(FetchDescriptor<Recipe>(predicate: #Predicate { !$0.isLibrary }))
        #expect(mine.map(\.name) == ["Os meus ovos"])
        #expect(mine.first?.nutritionPerServing != nil)
        #expect(try context.fetchCount(FetchDescriptor<Recipe>()) == 55)
        // Restoring again gives the same export, so nothing was lost on the way.
        #expect(try BackupService.makeBackup(of: context, now: original.exportedAt) == original)
    }

    @Test func restoringReplacesMyRecipesAndWeeks() throws {
        let emptyStore = try Self.store()
        let empty = try BackupService.makeBackup(of: emptyStore.mainContext)
        let target = try Self.storeWithMyData()
        let context = target.mainContext

        let summary = try BackupService.restore(empty, into: context)

        #expect(summary.recipes == 0)
        #expect(try context.fetchCount(FetchDescriptor<Recipe>(predicate: #Predicate { !$0.isLibrary })) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Week>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Recipe>()) == 54)
    }

    @Test func otherFilesAreRefused() throws {
        #expect(throws: Backup.ReadError.notABackup) {
            try Backup.decode(from: Data(#"{"recipes": []}"#.utf8))
        }
        #expect(throws: Backup.ReadError.newerVersion(2)) {
            try Backup.decode(from: Data(#"{"format": "planmymeals-backup", "version": 2}"#.utf8))
        }
    }

    @Test func ingredientsOfFoodsThatNoLongerExistAreReported() throws {
        let source = try Self.storeWithMyData()
        var backup = try BackupService.makeBackup(of: source.mainContext)
        backup.recipes[0].ingredients.append(RecipeSeed.Ingredient(food: "abobora", amount: 100, unit: .gram))

        let target = try Self.store()
        let summary = try BackupService.restore(backup, into: target.mainContext)

        #expect(summary.missingFoods == ["abobora"])
    }
}
