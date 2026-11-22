import SwiftUI

/// The week's meal plan. Only the empty state exists so far.
struct PlanView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "Ainda não há plano",
                systemImage: "calendar",
                description: Text("Define as metas e a semana-tipo para gerar o plano da semana.")
            )
            .navigationTitle("Plano")
        }
    }
}

#Preview {
    PlanView()
}
