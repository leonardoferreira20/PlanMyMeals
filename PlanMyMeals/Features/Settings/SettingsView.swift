import SwiftData
import SwiftUI

/// App settings.
struct SettingsView: View {
    @Query private var foods: [Food]
    @Query private var profiles: [UserProfile]
    @Query private var weekTemplates: [WeekTemplate]

    var body: some View {
        NavigationStack {
            List {
                if let profile = profiles.first {
                    Section("Plano") {
                        NavigationLink {
                            TargetsView(profile: profile)
                        } label: {
                            LabeledContent("Metas") {
                                if let targets = profile.targets {
                                    Text("\(targets.energyKcal, format: .number.precision(.fractionLength(0))) kcal · \(targets.protein, format: .number.precision(.fractionLength(0))) g")
                                } else {
                                    Text("Por definir")
                                }
                            }
                        }
                        if let template = weekTemplates.first {
                            NavigationLink("Semana-tipo") {
                                WeekTemplateView(template: template, profile: profile)
                            }
                        }
                        NavigationLink("Preferências") {
                            PreferencesView(profile: profile)
                        }
                        NavigationLink("Supermercados") {
                            SupermarketsView()
                        }
                    }
                }
                Section {
                    NavigationLink {
                        FoodsView()
                    } label: {
                        LabeledContent("Alimentos") {
                            Text(foods.count, format: .number)
                        }
                    }
                } header: {
                    Text("Dados")
                } footer: {
                    // A footer only shows its first view, so the sources go in one stack.
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(dataSources, id: \.self) { source in
                            Text("Dados nutricionais: \(source).")
                        }
                    }
                }
                Section {
                    NavigationLink("Cópia de segurança") {
                        BackupView()
                    }
                } footer: {
                    Text("Os dados só existem neste iPhone: exporta uma cópia de vez em quando.")
                }
                Section("Sobre") {
                    LabeledContent("Versão", value: appVersion)
                }
            }
            .navigationTitle("Definições")
        }
    }

    private var dataSources: [String] {
        Set(foods.compactMap(\.dataSource)).sorted()
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }
}

#Preview {
    SettingsView()
        .modelContainer(previewContainer())
}
