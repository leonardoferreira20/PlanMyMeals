import SwiftUI

/// Everything the app knows about one food: nutrition, unit weights, store section and data source.
struct FoodDetailView: View {
    let food: Food

    var body: some View {
        List {
            if let nutrition = food.nutritionPer100g {
                Section("Por 100 g") {
                    NutritionRows(nutrition: nutrition)
                }
            } else {
                Section {
                    Text("Ainda não há dados nutricionais para este alimento. As receitas que o usam ficam sem totais.")
                }
            }

            if food.gramsPerPiece != nil || food.gramsPerMilliliter != nil {
                Section("Medidas") {
                    if let gramsPerPiece = food.gramsPerPiece {
                        GramsRow(label: "1 \(food.pieceName ?? "unidade")", grams: gramsPerPiece)
                    }
                    if let gramsPerMilliliter = food.gramsPerMilliliter {
                        LabeledContent("1 ml") {
                            Text("\(gramsPerMilliliter, format: .number.precision(.fractionLength(0...2))) g")
                        }
                    }
                }
            }

            Section("Supermercado") {
                LabeledContent("Secção", value: food.section.displayName)
            }

            Section {
                if let insaName = food.insaName, let insaCode = food.insaCode {
                    LabeledContent {
                        Text(insaCode)
                    } label: {
                        Text(insaName)
                    }
                }
                if let note = food.note {
                    Text(note)
                }
            } header: {
                Text("Origem dos dados")
            } footer: {
                if let dataSource = food.dataSource {
                    Text("Fonte: \(dataSource).")
                }
            }
        }
        .navigationTitle(food.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        FoodDetailView(food: {
            let food = Food(
                key: "ovo",
                name: "Ovo",
                section: .dairyAndEggs,
                nutritionPer100g: NutritionFacts(energyKcal: 143, protein: 12.6, carbohydrates: 0.5, fat: 10.1),
                conversion: FoodConversion(gramsPerPiece: 50)
            )
            food.insaCode = "83"
            food.insaName = "Ovo de galinha inteiro, cru"
            food.dataSource = "Base de Dados da Composição de Alimentos. INSA. v 7.1 - 2026"
            food.note = "Ovo M sem casca."
            return food
        }())
    }
}
