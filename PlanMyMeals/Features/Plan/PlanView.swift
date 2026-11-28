import SwiftData
import SwiftUI

/// The week's meal plan (CLAUDE.md, 4.4): what to eat at each meal, with each day's totals against the
/// targets.
struct PlanView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var model: PlanScreenModel?

    var body: some View {
        NavigationStack {
            Group {
                if let model {
                    PlanList(model: model)
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("Plano")
        }
        .onAppear {
            if let model {
                model.refresh()
            } else {
                model = PlanScreenModel(context: modelContext)
            }
        }
    }
}

private struct PlanList: View {
    let model: PlanScreenModel
    @State private var editing: MealSlotKey?

    var body: some View {
        List {
            Section {
                WeekSwitcher(model: model)
            } footer: {
                if let targets = model.profile.targets {
                    Text("Metas por dia: \(targets.energyKcal, format: .number.precision(.fractionLength(0))) kcal ± \(targets.energyTolerance, format: .percent) e pelo menos \(targets.protein, format: .number.precision(.fractionLength(0))) g de proteína.")
                }
            }

            if !model.canPlan {
                Section {
                    Text("Define as metas em Definições → Metas para gerar o plano.")
                        .foregroundStyle(.secondary)
                }
            } else if model.week == nil {
                Section {
                    Button("Gerar plano", systemImage: "wand.and.stars") {
                        model.generate()
                    }
                } footer: {
                    Text("O plano parte da semana-tipo (Definições → Semana-tipo). Depois podes mudar qualquer refeição só nesta semana, por exemplo um jantar fora.")
                }
            } else {
                if model.needsAdjusting {
                    Section {
                        Button("Ajustar o plano", systemImage: "slider.horizontal.3") {
                            model.adjustPlan()
                        }
                    } footer: {
                        Text("Há refeições por planear ou dias fora das metas. Ajustar dá um prato às que não têm e escolhe de novo as porções; só troca pratos não mantidos nos dias que continuem fora das metas.")
                    }
                }
                ForEach(Weekday.allCases, id: \.self) { day in
                    DaySection(model: model, day: day, editing: $editing)
                }
                Section {
                    Text("Valores calculados pela app a partir dos ingredientes de cada receita.")
                    ForEach(model.dataSources, id: \.self) { source in
                        Text("Fonte: \(source).")
                    }
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
        }
        .toolbar {
            if model.week != nil {
                ToolbarItem(placement: .primaryAction) {
                    Button("Gerar outra vez", systemImage: "arrow.clockwise") {
                        model.regenerate()
                    }
                }
                ToolbarItem(placement: .secondaryAction) {
                    Button("Recomeçar com a semana-tipo", systemImage: "arrow.uturn.backward") {
                        model.restartFromTemplate()
                    }
                }
            }
        }
        .sheet(item: $editing) { key in
            NavigationStack {
                MealEditorView(model: model, key: key)
            }
        }
    }
}

/// The week on show, with buttons to go to the one before or after.
struct WeekSwitcher: View {
    let model: PlanScreenModel

    var body: some View {
        HStack {
            Button("Semana anterior", systemImage: "chevron.left") {
                model.showWeek(byAdding: -1)
            }
            Spacer()
            VStack(spacing: 2) {
                Text(title)
                    .font(.headline)
                Text("\(model.date(of: .monday), format: .dateTime.day().month(.abbreviated)) – \(model.date(of: .sunday), format: .dateTime.day().month(.abbreviated))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Semana seguinte", systemImage: "chevron.right") {
                model.showWeek(byAdding: 1)
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
    }

    private var title: String {
        switch model.weekOffset {
        case 0: "Esta semana"
        case 1: "Próxima semana"
        case -1: "Semana passada"
        default: "Semana"
        }
    }
}

private struct DaySection: View {
    let model: PlanScreenModel
    let day: Weekday
    @Binding var editing: MealSlotKey?

    var body: some View {
        Section {
            ForEach(model.meals, id: \.self) { meal in
                let key = MealSlotKey(day: day, meal: meal)
                Button {
                    editing = key
                } label: {
                    MealRow(model: model, key: key)
                }
                // Keep the row's own colours instead of the accent colour of buttons.
                .tint(.primary)
            }
        } header: {
            HStack(alignment: .firstTextBaseline) {
                Text("\(day.mediumName), \(model.date(of: day), format: .dateTime.day().month(.abbreviated))")
                    .lineLimit(1)
                Spacer()
                if let summary = model.summary(on: day) {
                    Label {
                        Text("\(summary.energyKcal, format: .number.precision(.fractionLength(0))) kcal · \(summary.protein, format: .number.precision(.fractionLength(0))) g")
                    } icon: {
                        Image(systemName: summary.isWithinTargets ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    }
                    .font(.subheadline)
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundStyle(summary.isWithinTargets ? .green : .orange)
                }
            }
        }
    }
}

/// One meal of the plan: where it's eaten and, when it's cooked at home, the dish, its portion and soup.
private struct MealRow: View {
    let model: PlanScreenModel
    let key: MealSlotKey

    var body: some View {
        let status = model.status(at: key)
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(key.meal.displayName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                if status != .home {
                    Text(status.displayName)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(status.tint)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(status.tint.opacity(0.15), in: .capsule)
                }
                Spacer()
                if model.isLocked(key) {
                    Image(systemName: "lock.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Mantida")
                }
            }
            switch status {
            case .home, .packed:
                if let entry = model.entry(at: key) {
                    DishLines(model: model, key: key, entry: entry)
                } else {
                    Text("Por planear")
                        .foregroundStyle(.orange)
                }
            case .eatingOut:
                let estimate = model.estimate(at: key)
                Text("Conta \(estimate.energyKcal, format: .number.precision(.fractionLength(0))) kcal · \(estimate.protein, format: .number.precision(.fractionLength(0))) g de proteína")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            case .skipped:
                Text("Não conta para o dia")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct DishLines: View {
    let model: PlanScreenModel
    let key: MealSlotKey
    let entry: MealPlanEntry

    var body: some View {
        Text(model.name(of: entry.main))
            .foregroundStyle(.primary)
        if let nutrition = model.nutrition(of: entry.main) {
            Text("\(MealNames.portion(entry.main.portion)) · \(nutrition.energyKcal, format: .number.precision(.fractionLength(0))) kcal · \(nutrition.protein, format: .number.precision(.fractionLength(0))) g de proteína")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        Group {
            if let source = entry.main.leftoverOf {
                Text("Sobras \(MealNames.of(source))")
            } else if let next = model.leftovers(of: key).first {
                Text("Faz também \(MealNames.the(next))")
            }
            if let soup = entry.soup {
                Text("Sopa: \(model.name(of: soup))\(soup.leftoverOf == nil ? ", a fazer hoje" : "")")
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}

/// How to name meals and portions in a sentence, e.g. "o jantar de segunda-feira" or "1,5 doses".
enum MealNames {
    /// "1 dose" or "1,5 doses".
    static func portion(_ portion: Double) -> Text {
        Text("\(portion, format: .number) \(portion > 1 ? "doses" : "dose")")
    }

    /// "o jantar de segunda-feira".
    static func the(_ key: MealSlotKey) -> String {
        "\(key.meal == .supper ? "a" : "o") \(key.meal.displayName.lowercased()) de \(key.day.displayName.lowercased())"
    }

    /// "do jantar de segunda-feira".
    static func of(_ key: MealSlotKey) -> String {
        "d\(the(key))"
    }
}

#Preview {
    PlanView()
        .modelContainer(previewContainer())
}
