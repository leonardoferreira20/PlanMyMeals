import SwiftData
import SwiftUI

/// Writes a new recipe of mine or changes one. Nothing is saved until "Guardar".
struct RecipeEditorView: View {
    /// The recipe being changed, or nil for a new one (possibly a copy, in `draft`).
    let recipe: Recipe?
    @State var draft: RecipeDraft
    /// Called with the saved recipe.
    var onSave: (Recipe) -> Void = { _ in }

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var foods: [Food]
    @State private var isPickingFood = false
    @State private var saveFailed = false

    var body: some View {
        Form {
            Section("Receita") {
                TextField("Nome", text: $draft.name)
                Picker("Categoria", selection: $draft.category) {
                    ForEach(RecipeCategory.allCases, id: \.self) { category in
                        Text(category.displayName).tag(category)
                    }
                }
            }

            Section {
                ForEach(MealType.allCases, id: \.self) { meal in
                    Toggle(meal.displayName, isOn: Binding(
                        get: { draft.mealTypes.contains(meal) },
                        set: { isOn in
                            if isOn { draft.mealTypes.insert(meal) } else { draft.mealTypes.remove(meal) }
                        }
                    ))
                }
            } header: {
                Text("Serve para")
            } footer: {
                if draft.category == .soup {
                    Text("As sopas entram como entrada do almoço e do jantar.")
                }
            }

            Section("Doses e conservação") {
                Stepper(value: $draft.servings, in: 1...12) {
                    LabeledContent("Doses") { Text(draft.servings, format: .number) }
                }
                Stepper(value: $draft.prepMinutes, in: 0...180, step: 5) {
                    LabeledContent("Tempo") { Text("\(draft.prepMinutes) min") }
                }
                Toggle("Vai na marmita", isOn: $draft.packable)
                Stepper(value: $draft.fridgeDays, in: 0...7) {
                    LabeledContent("Frigorífico") {
                        Text(draft.fridgeDays == 0 ? "Comer no dia" : draft.fridgeDays == 1 ? "1 dia" : "\(draft.fridgeDays) dias")
                    }
                }
                Toggle("Congela", isOn: $draft.freezable)
            }

            Section {
                ForEach($draft.ingredients) { $ingredient in
                    IngredientEditorRow(ingredient: $ingredient, food: food(ingredient.foodKey))
                }
                .onDelete { draft.ingredients.remove(atOffsets: $0) }
                Button("Acrescentar ingrediente", systemImage: "plus") {
                    isPickingFood = true
                }
            } header: {
                Text(draft.servings == 1 ? "Ingredientes para 1 dose" : "Ingredientes para \(draft.servings) doses")
            } footer: {
                Text("Quantidades em peso cru, como se compra. Desliza para a esquerda para tirar um ingrediente.")
            }

            Section {
                if let nutrition = draft.nutritionPerServing(foods: nutritionByFood) {
                    NutritionRows(nutrition: nutrition)
                } else {
                    Text("Os valores aparecem quando todos os ingredientes tiverem quantidade e dados nutricionais.")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Por dose")
            } footer: {
                Text("Calculado pela app a partir dos ingredientes.")
            }

            Section("Preparação") {
                ForEach($draft.steps) { $step in
                    TextField("Passo", text: $step.text, axis: .vertical)
                }
                .onDelete { draft.steps.remove(atOffsets: $0) }
                Button("Acrescentar passo", systemImage: "plus") {
                    draft.addStep()
                }
            }

            if !problems.isEmpty {
                Section {
                    ForEach(problems, id: \.self) { problem in
                        Label(problem, systemImage: "exclamationmark.circle")
                            .foregroundStyle(.orange)
                    }
                }
            }
        }
        .navigationTitle(recipe == nil ? "Nova receita" : "Editar receita")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancelar") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Guardar", action: save)
                    .disabled(!problems.isEmpty)
            }
        }
        .sheet(isPresented: $isPickingFood) {
            NavigationStack {
                FoodPickerView { food in
                    let unit: MeasureUnit = food.gramsPerPiece != nil ? .piece : .gram
                    draft.addIngredient(foodKey: food.key, unit: unit)
                }
            }
        }
        .alert("Não foi possível guardar a receita", isPresented: $saveFailed) {
            Button("OK", role: .cancel) {}
        }
    }

    private var foodsByKey: [String: Food] {
        Dictionary(foods.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private func food(_ key: String) -> Food? {
        foodsByKey[key]
    }

    private var nutritionByFood: [String: (nutrition: NutritionFacts?, conversion: FoodConversion)] {
        foodsByKey.mapValues { ($0.nutritionPer100g, $0.conversion) }
    }

    private var problems: [String] {
        draft.problems(conversions: foodsByKey.mapValues(\.conversion))
    }

    private func save() {
        do {
            let saved = try Recipe.save(draft, into: recipe, context: modelContext)
            onSave(saved)
            dismiss()
        } catch {
            saveFailed = true
        }
    }
}

/// One ingredient: the food, how much and in what unit.
private struct IngredientEditorRow: View {
    @Binding var ingredient: RecipeDraft.Ingredient
    let food: Food?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(food?.name ?? "Alimento em falta")
            HStack {
                Spacer()
                if ingredient.unit != .toTaste {
                    NumberField(value: $ingredient.amount, fractionDigits: 2, placeholder: "Quantidade")
                        .frame(width: 110)
                }
                Picker("Unidade", selection: $ingredient.unit) {
                    ForEach(RecipeDraft.units(for: food?.conversion), id: \.self) { unit in
                        Text(unitName(unit)).tag(unit)
                    }
                }
                .labelsHidden()
            }
        }
    }

    private func unitName(_ unit: MeasureUnit) -> String {
        switch unit {
        case .gram: "g"
        case .milliliter: "ml"
        case .piece: food?.pieceName.map { "\($0)s" } ?? "unidades"
        case .toTaste: "q.b."
        }
    }
}

/// The food base, to choose an ingredient.
struct FoodPickerView: View {
    let onPick: (Food) -> Void
    @Environment(\.dismiss) private var dismiss
    @Query private var foods: [Food]
    @State private var searchText = ""

    var body: some View {
        List {
            ForEach(StoreSection.allCases, id: \.self) { section in
                let foodsInSection = matching.filter { $0.section == section }
                if !foodsInSection.isEmpty {
                    Section(section.displayName) {
                        ForEach(foodsInSection) { food in
                            Button {
                                onPick(food)
                                dismiss()
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(food.name)
                                    if !food.hasNutrition {
                                        Text("Sem dados nutricionais")
                                            .font(.subheadline)
                                            .foregroundStyle(.orange)
                                    }
                                }
                            }
                            .tint(.primary)
                        }
                    }
                }
            }
        }
        .overlay {
            if matching.isEmpty {
                ContentUnavailableView.search(text: searchText)
            }
        }
        .searchable(text: $searchText, prompt: "Procurar alimento")
        .navigationTitle("Escolher alimento")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancelar") { dismiss() }
            }
        }
    }

    private var matching: [Food] {
        foods
            .filter { searchText.isEmpty || $0.name.localizedStandardContains(searchText) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

#Preview {
    let container = previewContainer()
    var draft = RecipeDraft()
    draft.name = "Frango com arroz"
    draft.mealTypes = [.lunch, .dinner]
    draft.addIngredient(foodKey: "peito-frango", amount: 300)
    draft.addIngredient(foodKey: "ovo", amount: 2, unit: .piece)
    draft.addStep("Grelha o frango.")
    return NavigationStack {
        RecipeEditorView(recipe: nil, draft: draft)
    }
    .modelContainer(container)
}
