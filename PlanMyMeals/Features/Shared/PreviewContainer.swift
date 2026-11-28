import SwiftData

/// An in-memory store for previews, with the bundled foods and recipes, an empty profile and the proposed
/// week template.
@MainActor
func previewContainer() -> ModelContainer {
    let container = try! ModelContainer(
        for: Food.self, Recipe.self, RecipeIngredient.self, UserProfile.self, WeekTemplate.self, Week.self, Supermarket.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    try? FoodSeedImporter.importBundledFoods(into: container.mainContext)
    try? RecipeSeedImporter.importBundledRecipes(into: container.mainContext)
    _ = try? UserProfile.fetchOrCreate(in: container.mainContext)
    _ = try? WeekTemplate.fetchOrCreate(in: container.mainContext)
    try? Supermarket.insertDefaults(into: container.mainContext)
    return container
}
