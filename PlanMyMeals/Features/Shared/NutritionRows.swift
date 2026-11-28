import SwiftUI

/// Energy and macronutrients, one row each, for a `List` section.
struct NutritionRows: View {
    let nutrition: NutritionFacts

    var body: some View {
        LabeledContent("Energia") {
            Text("\(nutrition.energyKcal, format: .number.precision(.fractionLength(0))) kcal")
        }
        GramsRow(label: "Proteína", grams: nutrition.protein)
        GramsRow(label: "Hidratos de carbono", grams: nutrition.carbohydrates)
        GramsRow(label: "Gordura", grams: nutrition.fat)
        GramsRow(label: "Fibra", grams: nutrition.fiber)
    }
}

/// A label with a weight, e.g. "Proteína  12,6 g".
struct GramsRow: View {
    let label: String
    let grams: Double

    var body: some View {
        LabeledContent(label) {
            Text("\(grams, format: .number.precision(.fractionLength(0...1))) g")
        }
    }
}
