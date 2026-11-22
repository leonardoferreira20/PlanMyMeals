import SwiftUI

/// The shopping list built from the plan. Only the empty state exists so far.
struct ShoppingListView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "A lista está vazia",
                systemImage: "cart",
                description: Text("A lista de compras é feita a partir do plano da semana.")
            )
            .navigationTitle("Lista de compras")
        }
    }
}

#Preview {
    ShoppingListView()
}
