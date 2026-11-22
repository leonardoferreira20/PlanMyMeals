import SwiftData
import SwiftUI

/// The recipe library.
struct RecipesView: View {
    @Query(sort: \Recipe.name) private var recipes: [Recipe]

    var body: some View {
        NavigationStack {
            Group {
                if recipes.isEmpty {
                    ContentUnavailableView(
                        "Ainda não há receitas",
                        systemImage: "fork.knife",
                        description: Text("A biblioteca inicial de receitas vai aparecer aqui.")
                    )
                } else {
                    List(recipes) { recipe in
                        Text(recipe.name)
                    }
                }
            }
            .navigationTitle("Receitas")
        }
    }
}

#Preview {
    RecipesView()
        .modelContainer(for: [Food.self, Recipe.self, RecipeIngredient.self], inMemory: true)
}
