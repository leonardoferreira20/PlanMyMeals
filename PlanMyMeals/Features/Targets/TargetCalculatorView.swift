import SwiftData
import SwiftUI

/// Proposes daily targets from the body data with Mifflin-St Jeor. The targets only change with "Usar".
struct TargetCalculatorView: View {
    @Bindable var profile: UserProfile
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Section("Perfil") {
                Picker("Sexo", selection: $profile.sex) {
                    Text("—").tag(Sex?.none)
                    ForEach(Sex.allCases, id: \.self) { sex in
                        Text(sex.displayName).tag(Sex?.some(sex))
                    }
                }
                LabeledContent("Ano de nascimento") {
                    NumberField(value: birthYear)
                }
                LabeledContent("Altura") {
                    NumberField(value: $profile.heightCm, unit: "cm")
                }
                LabeledContent("Peso") {
                    NumberField(value: $profile.weightKg, unit: "kg", fractionDigits: 1)
                }
            }

            Section {
                Picker("Atividade", selection: $profile.activity) {
                    ForEach(ActivityLevel.allCases, id: \.self) { level in
                        Text(level.displayName).tag(level)
                    }
                }
                Picker("Objetivo", selection: $profile.goal) {
                    ForEach(WeightGoal.allCases, id: \.self) { goal in
                        Text(goal.displayName).tag(goal)
                    }
                }
                Stepper(value: $profile.proteinPerKg, in: 1...3, step: 0.1) {
                    LabeledContent("Proteína") {
                        Text("\(profile.proteinPerKg, format: .number.precision(.fractionLength(1))) g por kg")
                    }
                }
            } header: {
                Text("Atividade e objetivo")
            } footer: {
                Text("Atividade \(profile.activity.displayName.lowercased()): \(profile.activity.detail).")
            }

            Section {
                if let estimate {
                    LabeledContent("Metabolismo basal") {
                        kcal(estimate.basalKcal)
                    }
                    LabeledContent("Para manter o peso") {
                        kcal(estimate.maintenanceKcal)
                    }
                    LabeledContent("Energia por dia") {
                        kcal(estimate.targets.energyKcal)
                            .bold()
                    }
                    LabeledContent("Proteína por dia") {
                        Text("\(estimate.targets.protein, format: .number.precision(.fractionLength(0))) g")
                            .bold()
                    }
                } else if bodyProfile == nil {
                    Text("Preenche o sexo, o ano de nascimento, a altura e o peso.")
                        .foregroundStyle(.secondary)
                } else {
                    Text("Confirma o ano de nascimento, a altura e o peso: a fórmula é para adultos.")
                        .foregroundStyle(.orange)
                }
            } header: {
                Text("Metas propostas")
            } footer: {
                Text("Fórmula de Mifflin-St Jeor multiplicada pelo fator de atividade (\(profile.activity.factor, format: .number)). Para perder peso tira \(0.15, format: .percent) e para ganhar junta \(0.1, format: .percent).")
            }
        }
        .navigationTitle("Calcular metas")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Fechar") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Usar") {
                    if let estimate {
                        profile.apply(estimate.targets)
                    }
                    dismiss()
                }
                .disabled(estimate == nil)
            }
        }
    }

    private var bodyProfile: BodyProfile? {
        profile.bodyProfile(inYear: Calendar.current.component(.year, from: .now))
    }

    private var estimate: TargetEstimate? {
        guard let bodyProfile, bodyProfile.isPlausible else { return nil }
        return TargetCalculator.estimate(
            for: bodyProfile,
            energyTolerance: Double(profile.energyTolerancePercent) / 100
        )
    }

    /// The birth year as the number field edits it.
    private var birthYear: Binding<Double?> {
        Binding(
            get: { profile.birthYear.map(Double.init) },
            set: { year in
                profile.birthYear = year.flatMap { (0...9999).contains($0) ? Int($0.rounded()) : nil }
            }
        )
    }

    private func kcal(_ value: Double) -> Text {
        Text("\(value, format: .number.precision(.fractionLength(0))) kcal")
    }
}

#Preview {
    let container = previewContainer()
    let profile = try! UserProfile.fetchOrCreate(in: container.mainContext)
    NavigationStack {
        TargetCalculatorView(profile: profile)
    }
    .modelContainer(container)
}
