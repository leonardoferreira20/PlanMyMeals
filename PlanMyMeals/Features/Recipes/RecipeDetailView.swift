import SwiftData
import SwiftUI

/// One recipe: nutrition of a serving, how it keeps, ingredients and steps.
struct RecipeDetailView: View {
    let recipe: Recipe

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var editor: EditorMode?
    @State private var isConfirmingDelete = false
    /// The copy just saved, to open it.
    @State private var copy: Recipe?

    private enum EditorMode: Identifiable {
        case edit, copy
        var id: Self { self }
    }

    var body: some View {
        List {
            Section {
                if recipe.isLibrary {
                    Label("Receita da biblioteca. Para a mudar, duplica-a: a cópia fica tua.", systemImage: "books.vertical")
                } else {
                    Label("Receita tua.", systemImage: "person")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            if let nutrition = recipe.nutritionPerServing {
                Section {
                    NutritionRows(nutrition: nutrition)
                } header: {
                    Text("Por dose")
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Calculado pela app a partir dos ingredientes.")
                        ForEach(dataSources, id: \.self) { source in
                            Text("Fonte: \(source).")
                        }
                    }
                }
            } else {
                Section {
                    Text("Falta informação nutricional de algum ingrediente, por isso esta receita ainda não tem totais.")
                }
            }

            Section("Detalhes") {
                LabeledContent("Refeições") {
                    Text(recipe.mealTypes.map(\.displayName), format: .list(type: .and))
                }
                LabeledContent("Tempo") {
                    Text("\(recipe.prepMinutes) min")
                }
                LabeledContent("Marmita", value: recipe.isPackable ? "Sim" : "Não")
                LabeledContent("Frigorífico", value: fridgeText)
                LabeledContent("Congela", value: recipe.isFreezable ? "Sim" : "Não")
            }

            Section {
                ForEach(recipe.sortedIngredients) { ingredient in
                    IngredientRow(ingredient: ingredient)
                }
            } header: {
                Text(recipe.servings == 1 ? "Ingredientes para 1 dose" : "Ingredientes para \(recipe.servings) doses")
            }

            Section("Preparação") {
                ForEach(Array(recipe.steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text("\(index + 1).")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Text(step)
                    }
                }
            }
        }
        .navigationTitle(recipe.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu("Ações", systemImage: "ellipsis") {
                    if !recipe.isLibrary {
                        Button("Editar", systemImage: "pencil") { editor = .edit }
                    }
                    Button("Duplicar", systemImage: "plus.square.on.square") { editor = .copy }
                    if !recipe.isLibrary {
                        Button("Apagar", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
                    }
                }
            }
        }
        .sheet(item: $editor) { mode in
            NavigationStack {
                RecipeEditorView(
                    recipe: mode == .edit ? recipe : nil,
                    draft: recipe.draft(asCopy: mode == .copy),
                    onSave: { saved in
                        if mode == .copy {
                            copy = saved
                        }
                    }
                )
            }
        }
        .navigationDestination(item: $copy) { copy in
            RecipeDetailView(recipe: copy)
        }
        .confirmationDialog("Apagar \(recipe.name)?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("Apagar receita", role: .destructive) {
                modelContext.delete(recipe)
                try? modelContext.save()
                dismiss()
            }
        } message: {
            Text("Nos planos que já a usam, essa refeição aparece como «Receita que já não existe» até a trocares.")
        }
    }

    private var fridgeText: String {
        switch recipe.fridgeDays {
        case ...0: "Comer no dia"
        case 1: "1 dia"
        default: "\(recipe.fridgeDays) dias"
        }
    }

    /// Where the values of the ingredients come from, shown with them (an INSA condition of use).
    private var dataSources: [String] {
        Set(recipe.sortedIngredients.compactMap { $0.food?.dataSource }).sorted()
    }
}

/// An ingredient with its amount, e.g. "Pão de mistura  2 fatias (70 g)".
private struct IngredientRow: View {
    let ingredient: RecipeIngredient

    var body: some View {
        LabeledContent {
            amount
        } label: {
            Text(ingredient.food?.name ?? "Alimento em falta")
        }
    }

    private var amount: Text {
        guard let quantity = ingredient.quantity else { return Text(verbatim: "—") }
        let value = quantity.amount
        switch quantity.unit {
        case .gram:
            return Text("\(value, format: .number.precision(.fractionLength(0...1))) g")
        case .milliliter:
            return Text("\(value, format: .number.precision(.fractionLength(0...1))) ml")
        case .piece:
            let unit = ingredient.food?.pieceName.map { value > 1 ? $0 + "s" : $0 } ?? "un"
            guard let food = ingredient.food, let grams = quantity.grams(using: food.conversion) else {
                return Text("\(value, format: .number.precision(.fractionLength(0...2))) \(unit)")
            }
            return Text("\(value, format: .number.precision(.fractionLength(0...2))) \(unit) (\(grams, format: .number.precision(.fractionLength(0))) g)")
        case .toTaste:
            return Text("q.b.")
        }
    }
}

#Preview {
    let container = previewContainer()
    let recipes = (try? container.mainContext.fetch(
        FetchDescriptor<Recipe>(predicate: #Predicate { $0.key == "frango-grelhado-arroz-brocolos" })
    )) ?? []
    NavigationStack {
        if let recipe = recipes.first {
            RecipeDetailView(recipe: recipe)
        }
    }
    .modelContainer(container)
}
