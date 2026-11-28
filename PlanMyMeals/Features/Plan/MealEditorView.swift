import SwiftUI

/// One meal of the planned week: where it's eaten that week and, when it's cooked at home, its dish,
/// portion and whether to keep it when planning again.
struct MealEditorView: View {
    let model: PlanScreenModel
    let key: MealSlotKey
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Section {
                Picker("Onde", selection: Binding(get: { model.status(at: key) }, set: { model.setStatus($0, at: key) })) {
                    ForEach(SlotStatus.allCases, id: \.self) { status in
                        Text(status.displayName).tag(status)
                    }
                }
                .pickerStyle(.segmented)
            } footer: {
                Text("Só nesta semana. Para mudar todas as semanas, usa a semana-tipo.")
            }

            switch model.status(at: key) {
            case .home, .packed:
                if let entry = model.entry(at: key) {
                    dish(entry)
                } else {
                    Section {
                        NavigationLink("Escolher receita") {
                            RecipePickerView(model: model, key: key)
                        }
                    } footer: {
                        Text("Esta refeição ainda não tem prato.")
                    }
                }
            case .eatingOut:
                estimate
            case .skipped:
                EmptyView()
            }
        }
        .navigationTitle("\(key.meal.displayName) de \(key.day.displayName.lowercased())")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("OK") { dismiss() }
            }
        }
    }

    @ViewBuilder
    private func dish(_ entry: MealPlanEntry) -> some View {
        Section {
            if let recipe = model.recipe(withKey: entry.main.recipeKey) {
                NavigationLink(model.name(of: entry.main)) {
                    RecipeDetailView(recipe: recipe)
                }
            } else {
                Text(model.name(of: entry.main))
            }
            Stepper(value: portion, in: 0.5...2, step: 0.25) {
                LabeledContent("Porção") {
                    MealNames.portion(entry.main.portion)
                }
            }
            if let nutrition = model.nutrition(of: entry.main) {
                LabeledContent("Energia") {
                    Text("\(nutrition.energyKcal, format: .number.precision(.fractionLength(0))) kcal")
                }
                LabeledContent("Proteína") {
                    Text("\(nutrition.protein, format: .number.precision(.fractionLength(0))) g")
                }
            }
            NavigationLink("Trocar de receita") {
                RecipePickerView(model: model, key: key)
            }
        } header: {
            Text("Prato")
        } footer: {
            if let source = entry.main.leftoverOf {
                Text("Sobras \(MealNames.of(source)).")
            } else if let next = model.leftovers(of: key).first {
                Text("Faz também \(MealNames.the(next)).")
            }
        }

        if let soup = entry.soup {
            Section("Sopa") {
                LabeledContent(model.name(of: soup)) {
                    Text(soup.leftoverOf == nil ? "A fazer hoje" : "Já feita")
                }
            }
        }

        Section {
            Toggle("Manter ao gerar outra vez", isOn: Binding(get: { model.isLocked(key) }, set: { model.setLocked($0, at: key) }))
        } footer: {
            Text("Uma refeição que mudes à mão fica mantida; as outras do dia ajustam as porções.")
        }
    }

    private var portion: Binding<Double> {
        Binding(
            get: { model.entry(at: key)?.main.portion ?? 1 },
            set: { model.setPortion($0, at: key) }
        )
    }

    private var estimate: some View {
        let usual = model.usualEstimates[key.meal]
        let set = model.estimateSetThisWeek(at: key)
        return Section {
            LabeledContent("Energia") {
                NumberField(
                    value: Binding(
                        get: { set?.energyKcal },
                        set: { model.setEstimate(EatingOutEstimate(energyKcal: $0, protein: model.estimateSetThisWeek(at: key)?.protein), at: key) }
                    ),
                    unit: "kcal",
                    placeholder: DecimalInput.format(usual?.energyKcal.rounded(), fractionDigits: 0)
                )
            }
            LabeledContent("Proteína") {
                NumberField(
                    value: Binding(
                        get: { set?.protein },
                        set: { model.setEstimate(EatingOutEstimate(energyKcal: model.estimateSetThisWeek(at: key)?.energyKcal, protein: $0), at: key) }
                    ),
                    unit: "g",
                    placeholder: DecimalInput.format(usual?.protein.rounded(), fractionDigits: 0)
                )
            }
        } header: {
            Text("Quanto conta")
        } footer: {
            Text("Só para esta refeição, por exemplo um restaurante em vez da cantina. Em branco, conta o valor habitual da semana-tipo (a cinzento). As outras refeições do dia ajustam-se.")
        }
    }
}
