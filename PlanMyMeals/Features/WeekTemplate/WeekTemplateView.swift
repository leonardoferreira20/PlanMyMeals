import SwiftData
import SwiftUI

/// The usual week (CLAUDE.md, 4.2): where each meal is eaten, when there's soup and what the meals eaten
/// out count for.
struct WeekTemplateView: View {
    @Bindable var template: WeekTemplate
    let profile: UserProfile

    var body: some View {
        Form {
            Section {
                if meals.isEmpty {
                    Text("Nenhuma refeição tem uma parte das metas. Dá-lhes uma percentagem em Metas.")
                        .foregroundStyle(.secondary)
                } else {
                    WeekGrid(template: template, meals: meals)
                }
            } header: {
                Text("Onde como")
            } footer: {
                Text("Toca numa refeição para escolher onde a comes. Só aparecem as refeições com uma parte das metas.")
            }

            Section {
                Toggle("Ao almoço", isOn: $template.soupAtLunch)
                Toggle("Ao jantar", isOn: $template.soupAtDinner)
            } header: {
                Text("Sopa")
            } footer: {
                Text("A sopa entra antes do prato nos dias em que essa refeição é em casa ou na marmita.")
            }

            Section {
                ForEach(meals, id: \.self) { meal in
                    LabeledContent(meal.displayName) {
                        // Fixed widths keep the kcal and the grams in columns.
                        HStack(spacing: 12) {
                            NumberField(
                                value: $template[dynamicMember: WeekTemplate.eatingOutKcalKeyPath(for: meal)],
                                unit: "kcal",
                                placeholder: DecimalInput.format(defaultEstimate(for: meal)?.energyKcal.rounded(), fractionDigits: 0)
                            )
                            .frame(width: 96)
                            NumberField(
                                value: $template[dynamicMember: WeekTemplate.eatingOutProteinKeyPath(for: meal)],
                                unit: "g",
                                placeholder: DecimalInput.format(defaultEstimate(for: meal)?.protein.rounded(), fractionDigits: 0)
                            )
                            .frame(width: 60)
                        }
                    }
                }
            } header: {
                Text("Quando como fora")
            } footer: {
                if profile.targets == nil {
                    Text("O que conta uma refeição fora no total do dia, para o plano compensar nas refeições em casa. Define as metas para ver os valores por defeito.")
                } else {
                    Text("O que conta uma refeição fora no total do dia, para o plano compensar nas refeições em casa. Em branco, conta como a parte dessa refeição nas metas (o valor a cinzento).")
                }
            }
        }
        .navigationTitle("Semana-tipo")
        .scrollDismissesKeyboard(.interactively)
    }

    private var meals: [MealType] {
        profile.distribution.activeMeals
    }

    /// The estimate of `meal` eaten out when nothing is set by hand: its share of the targets.
    private func defaultEstimate(for meal: MealType) -> MealTarget? {
        profile.targets.map { profile.distribution.eatingOutEstimate(for: meal, of: $0) }
    }
}

/// The week as a grid: a row for each day and a column for each meal in use.
private struct WeekGrid: View {
    let template: WeekTemplate
    let meals: [MealType]

    var body: some View {
        Grid(horizontalSpacing: 6, verticalSpacing: 6) {
            GridRow {
                Color.clear
                    .gridCellUnsizedAxes([.horizontal, .vertical])
                ForEach(meals, id: \.self) { meal in
                    Text(meal.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity)
                }
            }
            ForEach(Weekday.allCases, id: \.self) { day in
                GridRow {
                    Text(day.shortName)
                        .font(.subheadline)
                        .gridColumnAlignment(.leading)
                    ForEach(meals, id: \.self) { meal in
                        SlotMenu(
                            status: Binding(
                                get: { template.pattern.status(on: day, for: meal) },
                                set: { template.setStatus($0, on: day, for: meal) }
                            ),
                            day: day,
                            meal: meal
                        )
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }
}

/// One meal of the grid: shows where it's eaten and opens a menu to change it.
private struct SlotMenu: View {
    @Binding var status: SlotStatus
    let day: Weekday
    let meal: MealType

    var body: some View {
        Menu {
            Picker(selection: $status) {
                ForEach(SlotStatus.allCases, id: \.self) { status in
                    Label(status.displayName, systemImage: status.symbolName)
                        .tag(status)
                }
            } label: {
                Text("\(meal.displayName) de \(day.displayName.lowercased())")
            }
        } label: {
            Text(status.displayName)
                .font(.caption.weight(.medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(status.tint)
                .frame(maxWidth: .infinity, minHeight: 34)
                .background(status.tint.opacity(0.15), in: .rect(cornerRadius: 8))
        }
        // Without it, a tap anywhere in the grid's row would open every menu.
        .buttonStyle(.borderless)
        .accessibilityLabel("\(meal.displayName) de \(day.displayName.lowercased())")
        .accessibilityValue(status.displayName)
    }
}

extension SlotStatus {
    /// Color of the status in the week grid.
    var tint: Color {
        switch self {
        case .home: .green
        case .packed: .blue
        case .eatingOut: .orange
        case .skipped: .gray
        }
    }

    /// Symbol of the status in menus.
    var symbolName: String {
        switch self {
        case .home: "house"
        case .packed: "takeoutbag.and.cup.and.straw"
        case .eatingOut: "fork.knife"
        case .skipped: "minus.circle"
        }
    }
}

#Preview {
    let container = previewContainer()
    let template = try! WeekTemplate.fetchOrCreate(in: container.mainContext)
    let profile = try! UserProfile.fetchOrCreate(in: container.mainContext)
    NavigationStack {
        WeekTemplateView(template: template, profile: profile)
    }
    .modelContainer(container)
}
