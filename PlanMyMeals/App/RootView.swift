import SwiftData
import SwiftUI

/// Main navigation: one tab per area of the app.
struct RootView: View {
    var body: some View {
        TabView {
            Tab("Plano", systemImage: "calendar") {
                PlanView()
            }
            Tab("Lista", systemImage: "cart") {
                ShoppingListView()
            }
            Tab("Receitas", systemImage: "fork.knife") {
                RecipesView()
            }
            Tab("Definições", systemImage: "gearshape") {
                SettingsView()
            }
        }
    }
}

#Preview {
    RootView()
        .modelContainer(for: [Food.self, Recipe.self, RecipeIngredient.self], inMemory: true)
}
