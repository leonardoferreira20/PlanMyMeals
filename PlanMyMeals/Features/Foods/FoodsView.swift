import SwiftData
import SwiftUI

/// The food base: every food the recipes can use, by store section, with its nutrition per 100 g.
struct FoodsView: View {
    @Query private var foods: [Food]
    @State private var searchText = ""

    var body: some View {
        List {
            ForEach(groups) { group in
                Section(group.section.displayName) {
                    ForEach(group.foods) { food in
                        NavigationLink {
                            FoodDetailView(food: food)
                        } label: {
                            FoodRow(food: food)
                        }
                    }
                }
            }
            if !groups.isEmpty, !dataSources.isEmpty {
                Section {
                    ForEach(dataSources, id: \.self) { source in
                        Text("Fonte: \(source).")
                    }
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
        }
        .overlay {
            if foods.isEmpty {
                ContentUnavailableView("Ainda não há alimentos", systemImage: "carrot")
            } else if groups.isEmpty {
                ContentUnavailableView.search(text: searchText)
            }
        }
        .searchable(text: $searchText, prompt: "Procurar alimento")
        .navigationTitle("Alimentos")
    }

    /// Foods matching the search, by section in store order and by name within each section.
    private var groups: [FoodGroup] {
        let matching = searchText.isEmpty ? foods : foods.filter { $0.name.localizedStandardContains(searchText) }
        let foodsBySection = Dictionary(grouping: matching, by: \.section)
        return StoreSection.allCases.compactMap { section in
            guard let foods = foodsBySection[section] else { return nil }
            return FoodGroup(section: section, foods: foods.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending })
        }
    }

    private var dataSources: [String] {
        Set(foods.compactMap(\.dataSource)).sorted()
    }
}

private struct FoodGroup: Identifiable {
    let section: StoreSection
    let foods: [Food]

    var id: StoreSection { section }
}

private struct FoodRow: View {
    let food: Food

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(food.name)
            Group {
                if let nutrition = food.nutritionPer100g {
                    Text("Por 100 g: \(nutrition.energyKcal, format: .number.precision(.fractionLength(0))) kcal · \(nutrition.protein, format: .number.precision(.fractionLength(0...1))) g de proteína")
                        .foregroundStyle(.secondary)
                } else {
                    Text("Sem dados nutricionais")
                        .foregroundStyle(.orange)
                }
            }
            .font(.subheadline)
        }
    }
}

#Preview {
    NavigationStack {
        FoodsView()
    }
    .modelContainer(previewContainer())
}
