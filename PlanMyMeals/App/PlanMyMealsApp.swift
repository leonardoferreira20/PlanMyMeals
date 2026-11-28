import OSLog
import SwiftData
import SwiftUI

@main
struct PlanMyMealsApp: App {
    private let container: ModelContainer

    init() {
        do {
            container = try ModelContainer(
                for: Food.self, Recipe.self, RecipeIngredient.self, UserProfile.self, WeekTemplate.self, Week.self, Supermarket.self
            )
        } catch {
            fatalError("Could not open the data store: \(error)")
        }
        let context = container.mainContext
        let logger = Logger(subsystem: "pt.pessoal.PlanMyMeals", category: "launch")
        do {
            try FoodSeedImporter.importBundledFoods(into: context)
            // The recipes link to the foods by key, so they come second.
            try RecipeSeedImporter.importBundledRecipes(into: context)
        } catch {
            logger.error("Seed import failed: \(String(describing: error), privacy: .public)")
        }
        do {
            try UserProfile.fetchOrCreate(in: context)
            try WeekTemplate.fetchOrCreate(in: context)
            try Supermarket.insertDefaults(into: context)
        } catch {
            logger.error("Could not create the profile or the week template: \(String(describing: error), privacy: .public)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                // The interface is only in pt-PT, so numbers always use a decimal comma.
                .environment(\.locale, Locale(identifier: "pt_PT"))
        }
        .modelContainer(container)
    }
}
