import Foundation
import SwiftData

/// Keeps the foods of the bundled seed in the store.
///
/// The seed is the source of truth for the foods it lists: every launch inserts the new ones and
/// refreshes the stored ones with the same key, writing only what changed. Foods that aren't in the
/// seed are left alone.
enum FoodSeedImporter {
    enum ImportError: Error {
        case missingSeedFile
    }

    static func importBundledFoods(into context: ModelContext, bundle: Bundle = .main) throws {
        guard let url = bundle.url(forResource: "foods", withExtension: "json") else {
            throw ImportError.missingSeedFile
        }
        try importFoods(from: FoodSeedFile.decode(from: Data(contentsOf: url)), into: context)
    }

    /// Returns whether anything changed (and was saved).
    @discardableResult
    static func importFoods(from file: FoodSeedFile, into context: ModelContext) throws -> Bool {
        var storedFoods: [String: Food] = [:]
        for food in try context.fetch(FetchDescriptor<Food>()) where storedFoods[food.key] == nil {
            storedFoods[food.key] = food
        }
        for seed in file.foods {
            if let food = storedFoods[seed.key] {
                food.update(from: seed, source: file.source)
            } else {
                let food = Food(key: seed.key, name: seed.name, nutritionPer100g: nil)
                food.update(from: seed, source: file.source)
                context.insert(food)
                storedFoods[seed.key] = food
            }
        }
        guard context.hasChanges else { return false }
        try context.save()
        return true
    }
}

extension Food {
    /// Copies the seed values, touching only the properties that differ so unchanged foods aren't saved again.
    fileprivate func update(from seed: FoodSeed, source: String) {
        setIfChanged(\.name, seed.name)
        setIfChanged(\.sectionValue, seed.section.rawValue)
        setIfChanged(\.nutritionPer100g, seed.nutritionPer100g)
        setIfChanged(\.gramsPerPiece, seed.gramsPerPiece)
        setIfChanged(\.pieceName, seed.pieceName)
        setIfChanged(\.gramsPerMilliliter, seed.gramsPerMilliliter)
        setIfChanged(\.packageGrams, seed.package?.grams)
        setIfChanged(\.packageName, seed.package?.name)
        setIfChanged(\.insaCode, seed.insa?.code)
        setIfChanged(\.insaName, seed.insa?.name)
        setIfChanged(\.dataSource, seed.insa == nil ? seed.nutritionSource : source)
        setIfChanged(\.note, seed.note)
    }
}
