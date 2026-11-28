import Foundation

/// The recipe library bundled with the app (`Resources/Seed/recipes.json`), written by hand from
/// `docs/receitas-iniciais.md`.
///
/// Its recipe format is the app's only JSON format for recipes. Ingredients point to the food base by
/// key, with raw weights for all the servings. There is no nutrition in it: the app computes it.
nonisolated struct RecipeSeedFile: Decodable, Sendable {
    var recipes: [RecipeSeed]

    static func decode(from data: Data) throws -> RecipeSeedFile {
        try JSONDecoder().decode(RecipeSeedFile.self, from: data)
    }
}

/// One recipe of the seed file.
nonisolated struct RecipeSeed: Codable, Equatable, Sendable {
    /// One ingredient line: a food of the base and how much of it goes into the whole recipe.
    nonisolated struct Ingredient: Codable, Equatable, Sendable {
        /// Key of the food, e.g. "peito-frango".
        var food: String
        /// Left out for "q.b." ingredients.
        var amount: Double?
        var unit: MeasureUnit

        var quantity: Quantity {
            Quantity(amount: amount ?? 0, unit: unit)
        }
    }

    var key: String
    var name: String
    var category: RecipeCategory
    var mealTypes: [MealType]
    var servings: Int
    var prepMinutes: Int
    /// Can be taken away in a lunch box ("marmita").
    var packable: Bool
    /// Days it keeps in the fridge once cooked; 0 to eat on the day.
    var fridgeDays: Int
    var freezable: Bool
    var ingredients: [Ingredient]
    var steps: [String]
}
