import Foundation
import SwiftData
import Testing
@testable import PlanMyMeals

@MainActor
struct FoodSeedImporterTests {
    private let container: ModelContainer

    init() throws {
        container = try ModelContainer(
            for: Food.self, Recipe.self, RecipeIngredient.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private var context: ModelContext { container.mainContext }

    /// An egg from the INSA table, hummus from a product label and bay leaf, with no values at all.
    private func seedFile(eggKcal: Double = 143) throws -> FoodSeedFile {
        let json = """
            {
              "source": "INSA. v 7.1 - 2026",
              "foods": [
                {
                  "key": "ovo",
                  "name": "Ovo",
                  "section": "dairyAndEggs",
                  "nutritionPer100g": {"energyKcal": \(eggKcal), "protein": 12.6, "carbohydrates": 0.5, "fat": 10.1, "fiber": 0},
                  "gramsPerPiece": 50,
                  "insa": {"code": "83", "name": "Ovo de galinha inteiro, cru"}
                },
                {
                  "key": "humus",
                  "name": "Húmus",
                  "section": "deli",
                  "nutritionPer100g": {"energyKcal": 242, "protein": 7.5, "carbohydrates": 10, "fat": 18, "fiber": 4.8},
                  "nutritionSource": "Open Food Facts (licença ODbL)"
                },
                {"key": "louro", "name": "Louro", "section": "pantry", "note": "Só q.b."}
              ]
            }
            """
        return try FoodSeedFile.decode(from: Data(json.utf8))
    }

    private func food(_ key: String) throws -> Food? {
        try context.fetch(FetchDescriptor<Food>(predicate: #Predicate { $0.key == key })).first
    }

    @Test func insertsTheFoodsOfTheSeed() throws {
        try FoodSeedImporter.importFoods(from: seedFile(), into: context)

        let egg = try #require(try food("ovo"))
        #expect(try context.fetchCount(FetchDescriptor<Food>()) == 3)
        #expect(egg.nutritionPer100g == NutritionFacts(energyKcal: 143, protein: 12.6, carbohydrates: 0.5, fat: 10.1))
        #expect(egg.section == .dairyAndEggs)
        #expect(egg.conversion == FoodConversion(gramsPerPiece: 50))
        #expect(egg.insaCode == "83")
        #expect(egg.dataSource == "INSA. v 7.1 - 2026")
    }

    @Test func foodsFromALabelKeepTheirOwnSource() throws {
        try FoodSeedImporter.importFoods(from: seedFile(), into: context)

        let hummus = try #require(try food("humus"))
        #expect(hummus.nutritionPer100g?.energyKcal == 242)
        #expect(hummus.insaCode == nil)
        #expect(hummus.dataSource == "Open Food Facts (licença ODbL)")
    }

    @Test func foodsWithoutValuesHaveNoNutritionNorSource() throws {
        try FoodSeedImporter.importFoods(from: seedFile(), into: context)

        let bayLeaf = try #require(try food("louro"))
        #expect(bayLeaf.nutritionPer100g == nil)
        #expect(bayLeaf.dataSource == nil)
        #expect(bayLeaf.note == "Só q.b.")
    }

    @Test func importingAgainUpdatesInsteadOfDuplicating() throws {
        try FoodSeedImporter.importFoods(from: seedFile(), into: context)
        try FoodSeedImporter.importFoods(from: seedFile(eggKcal: 150), into: context)

        let eggs = try context.fetch(FetchDescriptor<Food>(predicate: #Predicate { $0.key == "ovo" }))
        #expect(eggs.count == 1)
        #expect(eggs.first?.nutritionPer100g?.energyKcal == 150)
    }

    @Test func anUnchangedSeedSavesNothing() throws {
        #expect(try FoodSeedImporter.importFoods(from: seedFile(), into: context))
        #expect(try !FoodSeedImporter.importFoods(from: seedFile(), into: context))
    }

    @Test func foodsOutsideTheSeedAreKept() throws {
        context.insert(Food(key: "pao-caseiro", name: "Pão caseiro", nutritionPer100g: nil))

        try FoodSeedImporter.importFoods(from: seedFile(), into: context)

        #expect(try food("pao-caseiro") != nil)
        #expect(try context.fetchCount(FetchDescriptor<Food>()) == 4)
    }
}
