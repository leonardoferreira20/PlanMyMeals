import SwiftData
import SwiftUI

/// The supermarkets where I shop and, when there are several, where each store section is bought.
struct SupermarketsView: View {
    @Query(sort: \Supermarket.sortIndex) private var supermarkets: [Supermarket]

    var body: some View {
        Form {
            Section {
                ForEach(supermarkets) { store in
                    Toggle(store.name, isOn: Binding(get: { store.isSelected }, set: { store.isSelected = $0 }))
                }
            } header: {
                Text("Onde compro")
            } footer: {
                Text("A lista de compras arruma-se pelos supermercados escolhidos.")
            }

            if chosen.count > 1 {
                Section {
                    ForEach(StoreSection.allCases, id: \.self) { section in
                        Picker(section.displayName, selection: storeBinding(for: section)) {
                            ForEach(chosen) { store in
                                Text(store.name).tag(store.key)
                            }
                        }
                    }
                } header: {
                    Text("Onde compro cada secção")
                } footer: {
                    Text("As secções sem escolha vão para \(chosen.first?.name ?? "o primeiro supermercado").")
                }
            }
        }
        .navigationTitle("Supermercados")
    }

    private var chosen: [Supermarket] {
        supermarkets.filter(\.isSelected)
    }

    /// The store chosen for `section`, by key.
    private func storeBinding(for section: StoreSection) -> Binding<String> {
        Binding(
            get: { StoreAssignment.store(for: section, among: chosen.map(\.choice))?.key ?? "" },
            set: { key in
                guard let store = chosen.first(where: { $0.key == key }) else { return }
                Supermarket.assign(section, to: store, among: supermarkets)
            }
        )
    }
}

#Preview {
    NavigationStack {
        SupermarketsView()
    }
    .modelContainer(previewContainer())
}
