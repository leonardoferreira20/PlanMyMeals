import SwiftData
import SwiftUI

@main
struct PlanMyMealsApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: [Food.self, Recipe.self, RecipeIngredient.self])
    }
}
