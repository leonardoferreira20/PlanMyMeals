import SwiftData
import SwiftUI

/// What the meal planner avoids (CLAUDE.md, 4.1): longest preparation and excluded foods.
struct PreferencesView: View {
    @Bindable var profile: UserProfile

    var body: some View {
        Form {
            Section {
                Stepper(value: $profile.maxPrepMinutesOnWeekdays, in: 10...120, step: 5) {
                    LabeledContent("Dias úteis") {
                        Text("\(profile.maxPrepMinutesOnWeekdays) min")
                    }
                }
                Stepper(value: $profile.maxPrepMinutesOnWeekends, in: 10...120, step: 5) {
                    LabeledContent("Fim de semana") {
                        Text("\(profile.maxPrepMinutesOnWeekends) min")
                    }
                }
            } header: {
                Text("Tempo máximo de preparação")
            } footer: {
                Text("As sopas não contam, porque se fazem em quantidade.")
            }

            Section {
                NavigationLink {
                    ExcludedFoodsView(profile: profile)
                } label: {
                    LabeledContent("Alimentos excluídos") {
                        if profile.excludedFoodKeys.isEmpty {
                            Text("Nenhum")
                        } else {
                            Text(profile.excludedFoodKeys.count, format: .number)
                        }
                    }
                }
            } footer: {
                Text("O plano deixa de fora as receitas que os usam, por exemplo por alergia.")
            }
        }
        .navigationTitle("Preferências")
    }
}

/// The food base with a check on the foods the plan leaves out.
private struct ExcludedFoodsView: View {
    @Bindable var profile: UserProfile
    @Query private var foods: [Food]
    @State private var searchText = ""

    var body: some View {
        List {
            ForEach(StoreSection.allCases, id: \.self) { section in
                let foodsInSection = matchingFoods.filter { $0.section == section }
                if !foodsInSection.isEmpty {
                    Section(section.displayName) {
                        ForEach(foodsInSection) { food in
                            let isExcluded = profile.excludedFoodKeys.contains(food.key)
                            Button {
                                profile.setExcluded(!isExcluded, foodKey: food.key)
                            } label: {
                                HStack {
                                    Text(food.name)
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    if isExcluded {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(.tint)
                                    }
                                }
                            }
                            .accessibilityAddTraits(isExcluded ? .isSelected : [])
                        }
                    }
                }
            }
        }
        .overlay {
            if matchingFoods.isEmpty, !searchText.isEmpty {
                ContentUnavailableView.search(text: searchText)
            }
        }
        .searchable(text: $searchText, prompt: "Procurar alimento")
        .navigationTitle("Alimentos excluídos")
    }

    /// Foods matching the search, by name.
    private var matchingFoods: [Food] {
        foods
            .filter { searchText.isEmpty || $0.name.localizedStandardContains(searchText) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

#Preview {
    let container = previewContainer()
    let profile = try! UserProfile.fetchOrCreate(in: container.mainContext)
    NavigationStack {
        PreferencesView(profile: profile)
    }
    .modelContainer(container)
}
