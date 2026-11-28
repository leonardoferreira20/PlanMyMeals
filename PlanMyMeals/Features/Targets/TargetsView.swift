import SwiftData
import SwiftUI

/// The daily targets (energy with a tolerance and a minimum of protein) and how they're shared among meals.
struct TargetsView: View {
    @Bindable var profile: UserProfile
    @State private var isCalculatorPresented = false

    var body: some View {
        Form {
            Section {
                LabeledContent("Energia") {
                    NumberField(value: $profile.energyKcal, unit: "kcal")
                }
                Stepper(value: $profile.energyTolerancePercent, in: 1...15) {
                    LabeledContent("Tolerância") {
                        Text("± \(Double(profile.energyTolerancePercent) / 100, format: .percent)")
                    }
                }
                LabeledContent("Proteína (mínimo)") {
                    NumberField(value: $profile.protein, unit: "g")
                }
                Button("Calcular a partir do perfil") {
                    isCalculatorPresented = true
                }
            } header: {
                Text("Por dia")
            } footer: {
                if let targets = profile.targets, !targets.isPlausible {
                    Text("Confirma os valores: \(targets.energyKcal, format: .number.precision(.fractionLength(0))) kcal e \(targets.protein, format: .number.precision(.fractionLength(0))) g de proteína por dia parecem fora do normal.")
                        .foregroundStyle(.orange)
                } else if let targets = profile.targets {
                    Text("O plano vai procurar ficar entre \(targets.energyRange.lowerBound.rounded(), format: .number) e \(targets.energyRange.upperBound.rounded(), format: .number) kcal por dia, com pelo menos \(targets.protein, format: .number.precision(.fractionLength(0))) g de proteína.")
                } else {
                    Text("Escreve as metas ou calcula-as a partir do peso, da altura, da idade e da atividade.")
                }
            }

            Section {
                ForEach(MealType.allCases, id: \.self) { meal in
                    Stepper(value: $profile[dynamicMember: UserProfile.percentKeyPath(for: meal)], in: 0...100, step: 5) {
                        MealShareRow(
                            meal: meal,
                            percentage: profile.distribution.percentage(of: meal),
                            target: mealTargets?[meal]
                        )
                    }
                }
            } header: {
                Text("Distribuição pelas refeições")
            } footer: {
                // A footer only shows its first view, so the lines go in one stack.
                VStack(alignment: .leading, spacing: 4) {
                    let total = profile.distribution.total
                    if total == 100 {
                        Text("A soma dá \(1.0, format: .percent).")
                    } else {
                        Text("A soma dá \(Double(total) / 100, format: .percent): cada refeição fica com a sua parte em proporção.")
                    }
                    Text("As refeições a \(0.0, format: .percent) ficam fora da semana-tipo e do plano.")
                }
            }
        }
        .navigationTitle("Metas")
        .scrollDismissesKeyboard(.interactively)
        .sheet(isPresented: $isCalculatorPresented) {
            NavigationStack {
                TargetCalculatorView(profile: profile)
            }
        }
    }

    private var mealTargets: [MealType: MealTarget]? {
        profile.targets.map { profile.distribution.split($0) }
    }
}

/// A meal with its share of the day, e.g. "Almoço 35%" over "760 kcal · 50 g de proteína".
private struct MealShareRow: View {
    let meal: MealType
    let percentage: Int
    let target: MealTarget?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(meal.displayName)
                Text(Double(percentage) / 100, format: .percent)
                    .foregroundStyle(.secondary)
            }
            if let target, percentage > 0 {
                Text("\(target.energyKcal, format: .number.precision(.fractionLength(0))) kcal · \(target.protein, format: .number.precision(.fractionLength(0))) g de proteína")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

#Preview {
    let container = previewContainer()
    let profile = try! UserProfile.fetchOrCreate(in: container.mainContext)
    NavigationStack {
        TargetsView(profile: profile)
    }
    .modelContainer(container)
}
