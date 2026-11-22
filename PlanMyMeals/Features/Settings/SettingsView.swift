import SwiftUI

/// App settings.
struct SettingsView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Sobre") {
                    LabeledContent("Versão", value: appVersion)
                }
            }
            .navigationTitle("Definições")
        }
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }
}

#Preview {
    SettingsView()
}
