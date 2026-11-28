import Foundation
import Testing
@testable import PlanMyMeals

/// Checks the food base shipped with the app (`Resources/Seed/foods.json`).
struct BundledFoodsTests {
    private let file: FoodSeedFile

    init() throws {
        let url = try #require(Bundle.main.url(forResource: "foods", withExtension: "json"))
        file = try FoodSeedFile.decode(from: Data(contentsOf: url))
    }

    @Test func keysAreUniqueAndReadable() {
        let keys = file.foods.map(\.key)

        #expect(Set(keys).count == keys.count)
        for key in keys {
            #expect(key.wholeMatch(of: /[a-z0-9]+(-[a-z0-9]+)*/) != nil, "\(key)")
        }
    }

    @Test func theSourceIsTheINSATable() {
        #expect(file.source.contains("Instituto Nacional de Saúde Doutor Ricardo Jorge"))
    }

    @Test func nutritionAlwaysComesWithItsSource() {
        for food in file.foods {
            let sources = (food.insa == nil ? 0 : 1) + (food.nutritionSource == nil ? 0 : 1)
            #expect(sources == (food.nutritionPer100g == nil ? 0 : 1), "\(food.key)")
        }
    }

    @Test(arguments: [
        ("ovo", 143.0, 12.6),
        ("peito-frango", 108.0, 24.1),
        ("arroz-agulha", 347.0, 6.7),
        ("azeite", 899.0, 0.0),
    ])
    func valuesMatchTheINSATable(key: String, energyKcal: Double, protein: Double) throws {
        let food = try #require(file.foods.first { $0.key == key })

        #expect(food.nutritionPer100g?.energyKcal == energyKcal)
        #expect(food.nutritionPer100g?.protein == protein)
    }

    @Test func packagesAreReal() {
        let packed = file.foods.filter { $0.package != nil }
        #expect(packed.count > 40)
        for food in packed {
            #expect((food.package?.grams ?? 0) > 0, "\(food.key)")
            #expect(food.package?.name.isEmpty == false, "\(food.key)")
        }
    }
}
