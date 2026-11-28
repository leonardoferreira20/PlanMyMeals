import SwiftData
import SwiftUI

/// The recipe library, by category, with the nutrition of one serving.
struct RecipesView: View {
    @Query private var recipes: [Recipe]
    @State private var searchText = ""
    @State private var isCreating = false
    /// The recipe just created, to open it.
    @State private var created: Recipe?

    var body: some View {
        NavigationStack {
            List {
                ForEach(groups) { group in
                    Section(group.category.displayName) {
                        ForEach(group.recipes) { recipe in
                            NavigationLink {
                                RecipeDetailView(recipe: recipe)
                            } label: {
                                RecipeRow(recipe: recipe)
                            }
                        }
                    }
                }
                if !groups.isEmpty, !dataSources.isEmpty {
                    Section {
                        Text("Valores por dose, calculados pela app a partir dos ingredientes.")
                        ForEach(dataSources, id: \.self) { source in
                            Text("Fonte: \(source).")
                        }
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
            }
            .overlay {
                if recipes.isEmpty {
                    ContentUnavailableView("Ainda não há receitas", systemImage: "fork.knife")
                } else if groups.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                }
            }
            .searchable(text: $searchText, prompt: "Procurar receita ou ingrediente")
            .navigationTitle("Receitas")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Nova receita", systemImage: "plus") { isCreating = true }
                }
            }
            .sheet(isPresented: $isCreating) {
                NavigationStack {
                    RecipeEditorView(recipe: nil, draft: RecipeDraft(), onSave: { created = $0 })
                }
            }
            .navigationDestination(item: $created) { recipe in
                RecipeDetailView(recipe: recipe)
            }
        }
    }

    /// Recipes whose name or ingredients match the search, by category and by name within each one.
    private var groups: [RecipeGroup] {
        let matching = searchText.isEmpty ? recipes : recipes.filter { $0.matches(searchText) }
        let recipesByCategory = Dictionary(grouping: matching, by: \.category)
        return RecipeCategory.allCases.compactMap { category in
            guard let recipes = recipesByCategory[category] else { return nil }
            return RecipeGroup(
                category: category,
                recipes: recipes.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            )
        }
    }

    /// Where the values of the foods in the recipes come from, shown with them (an INSA condition of use).
    private var dataSources: [String] {
        Set(recipes.flatMap { $0.ingredients ?? [] }.compactMap { $0.food?.dataSource }).sorted()
    }
}

private extension Recipe {
    func matches(_ text: String) -> Bool {
        name.localizedStandardContains(text)
            || (ingredients ?? []).contains { $0.food?.name.localizedStandardContains(text) == true }
    }
}

private struct RecipeGroup: Identifiable {
    let category: RecipeCategory
    let recipes: [Recipe]

    var id: RecipeCategory { category }
}

private struct RecipeRow: View {
    let recipe: Recipe

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(recipe.name)
                if !recipe.isLibrary {
                    Text("Tua")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.blue)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(.blue.opacity(0.15), in: .capsule)
                }
            }
            Group {
                if let nutrition = recipe.nutritionPerServing {
                    Text("Por dose: \(nutrition.energyKcal, format: .number.precision(.fractionLength(0))) kcal · \(nutrition.protein, format: .number.precision(.fractionLength(0))) g de proteína")
                        .foregroundStyle(.secondary)
                } else {
                    Text("Sem dados nutricionais")
                        .foregroundStyle(.orange)
                }
            }
            .font(.subheadline)
        }
    }
}

#Preview {
    RecipesView()
        .modelContainer(previewContainer())
}
