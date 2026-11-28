import SwiftUI

/// The recipes that can go in one meal of the plan, best first, to change its dish.
struct RecipePickerView: View {
    let model: PlanScreenModel
    let key: MealSlotKey
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let current = model.entry(at: key)?.main
        List {
            Section {
                ForEach(model.alternatives(at: key).filter { $0 != current }, id: \.self) { dish in
                    Button {
                        model.replace(at: key, with: dish)
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(model.name(of: dish))
                                .foregroundStyle(.primary)
                            Group {
                                if let source = dish.leftoverOf {
                                    Text("Sobras \(MealNames.of(source))")
                                }
                                if let nutrition = model.nutrition(of: dish) {
                                    Text("\(MealNames.portion(dish.portion)) · \(nutrition.energyKcal, format: .number.precision(.fractionLength(0))) kcal · \(nutrition.protein, format: .number.precision(.fractionLength(0))) g de proteína")
                                }
                            }
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        }
                    }
                    .tint(.primary)
                }
            } footer: {
                Text("Primeiro as que melhor cabem nesta refeição e menos repetem a semana. A que escolheres fica mantida.")
            }
        }
        .navigationTitle("Trocar de receita")
        .navigationBarTitleDisplayMode(.inline)
    }
}
