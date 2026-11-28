import SwiftData
import SwiftUI

/// The week's shopping list (CLAUDE.md, 4.5): what the plan needs, by supermarket and store section,
/// rounded up to whole packages, plus items added by hand.
struct ShoppingListView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var model: PlanScreenModel?

    var body: some View {
        NavigationStack {
            Group {
                if let model {
                    ShoppingList(model: model)
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("Lista de compras")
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

/// The items of one store section, at one store.
private struct ShoppingGroup: Identifiable {
    var store: StoreChoice?
    var section: StoreSection
    var lines: [ShoppingLine]

    var id: String { "\(store?.key ?? "")/\(section.rawValue)" }
}

private struct ShoppingList: View {
    let model: PlanScreenModel
    @State private var newExtra = ""

    var body: some View {
        List {
            Section {
                WeekSwitcher(model: model)
            }
            if model.week == nil {
                Section {
                    Text("Esta semana ainda não tem plano. Gera-o no separador Plano e a lista aparece aqui.")
                        .foregroundStyle(.secondary)
                }
            } else {
                ForEach(groups) { group in
                    Section {
                        ForEach(group.lines, id: \.food.key) { line in
                            LineRow(model: model, line: line)
                        }
                    } header: {
                        if let store = group.store, model.stores.count > 1 {
                            Text("\(store.name) · \(group.section.displayName)")
                        } else {
                            Text(group.section.displayName)
                        }
                    }
                }
                if !toTaste.isEmpty {
                    Section {
                        ForEach(toTaste, id: \.food.key) { line in
                            LineRow(model: model, line: line)
                        }
                    } header: {
                        Text("Confirmar em casa")
                    } footer: {
                        Text("Usam-se q.b.: só é preciso comprar se faltarem.")
                    }
                }
                extras
            }
        }
    }

    private var extras: some View {
        Section {
            ForEach(model.shopping.extras) { item in
                CheckRow(name: item.name, detail: nil, isBought: item.isBought) {
                    model.setBought(!item.isBought, extra: item.id)
                }
            }
            .onDelete { model.removeExtras(at: $0) }
            HStack {
                TextField("Acrescentar artigo", text: $newExtra)
                    .onSubmit(add)
                    .submitLabel(.done)
                Button("Acrescentar", systemImage: "plus.circle.fill", action: add)
                    .labelStyle(.iconOnly)
                    .disabled(newExtra.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        } header: {
            Text("Outros artigos")
        } footer: {
            Text("Por exemplo, detergente ou café. Ficam só nesta semana.")
        }
    }

    private func add() {
        model.addExtra(named: newExtra)
        newExtra = ""
    }

    /// The foods to buy, by store (in the order they were chosen) and by section in store order.
    private var groups: [ShoppingGroup] {
        let lines = model.shoppingLines.filter { !$0.isToTasteOnly }
        let stores: [StoreChoice?] = model.stores.isEmpty ? [nil] : model.stores
        return stores.flatMap { store in
            StoreSection.allCases.compactMap { section -> ShoppingGroup? in
                let assigned = StoreAssignment.store(for: section, among: model.stores)
                guard assigned?.key == store?.key else { return nil }
                let inSection = lines.filter { $0.food.section == section }
                return inSection.isEmpty ? nil : ShoppingGroup(store: store, section: section, lines: inSection)
            }
        }
    }

    private var toTaste: [ShoppingLine] {
        model.shoppingLines.filter(\.isToTasteOnly)
    }
}

/// One food to buy, with how much.
private struct LineRow: View {
    let model: PlanScreenModel
    let line: ShoppingLine

    var body: some View {
        let isBought = model.isBought(line.food.key)
        CheckRow(name: line.food.name, detail: detail, isBought: isBought) {
            model.setBought(!isBought, foodKey: line.food.key)
        }
    }

    private var detail: Text? {
        // Liquids read better in millilitres.
        let density = line.food.conversion.gramsPerMilliliter
        let grams = amount(line.grams, density: density)
        if let packages = line.packages, let package = line.food.package {
            return Text("\(packages) \(package.name(for: packages)) de \(amount(package.grams, density: density)) · precisas de \(grams)")
        }
        if let pieces = line.pieces {
            let unit = line.food.pieceName.map { pieces > 1 ? $0 + "s" : $0 } ?? "un"
            return Text("\(pieces) \(unit) · \(grams)")
        }
        if line.isToTasteOnly {
            return nil
        }
        return grams
    }

    /// "750 g", or "750 ml" for a food with a density.
    private func amount(_ grams: Double, density: Double?) -> Text {
        if let density, density > 0 {
            return Text("\((grams / density / 10).rounded() * 10, format: .number) ml")
        }
        return Text("\(grams.rounded(), format: .number) g")
    }
}

/// A row that can be ticked off.
private struct CheckRow: View {
    let name: String
    let detail: Text?
    let isBought: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 12) {
                Image(systemName: isBought ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isBought ? AnyShapeStyle(.green) : AnyShapeStyle(.secondary))
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .strikethrough(isBought)
                        .foregroundStyle(isBought ? .secondary : .primary)
                    if let detail {
                        detail
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        // Keep the row's own colours instead of the accent colour of buttons.
        .tint(.primary)
        .accessibilityValue(isBought ? "Comprado" : "Por comprar")
    }
}

#Preview {
    ShoppingListView()
        .modelContainer(previewContainer())
}
