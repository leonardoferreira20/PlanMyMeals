/// The usual package of a food bought packed, e.g. a can of 240 g of beans.
nonisolated struct FoodPackage: Hashable, Codable, Sendable {
    /// Grams in one package (drained, for cans and jars).
    var grams: Double
    /// What it's called, e.g. "lata" or "pacote".
    var name: String

    /// "lata" or "latas", "embalagem" or "embalagens".
    func name(for count: Int) -> String {
        guard count != 1 else { return name }
        if name.hasSuffix("m") {
            return String(name.dropLast()) + "ns"
        }
        if name.hasSuffix("ão") {
            return String(name.dropLast(2)) + "ães"
        }
        return name + "s"
    }
}

/// A food as the shopping list sees it.
nonisolated struct ShoppingFood: Equatable, Sendable {
    var key: String
    var name: String
    var section: StoreSection
    var conversion: FoodConversion
    var pieceName: String?
    var package: FoodPackage?
}

/// One ingredient line of a recipe, for the shopping list: how much of a food the whole recipe takes.
nonisolated struct ShoppingIngredient: Equatable, Sendable {
    var foodKey: String
    var quantity: Quantity
}

/// A recipe as the shopping list sees it.
nonisolated struct ShoppingRecipe: Equatable, Sendable {
    var key: String
    var servings: Int
    var ingredients: [ShoppingIngredient]
}

/// One food to buy for the week.
nonisolated struct ShoppingLine: Equatable, Sendable {
    var food: ShoppingFood
    /// Grams the plan uses; 0 for foods used only "q.b.", which are only checked at home.
    var grams: Double
    /// Packages to buy, for foods bought packed.
    var packages: Int?
    /// Pieces to buy, for foods bought by the piece and not packed (e.g. 3 apples).
    var pieces: Int?

    var isToTasteOnly: Bool {
        grams == 0
    }
}

/// Turns a week's plan into what to buy (CLAUDE.md, 4.5): adds up the ingredients of every dish, converts
/// them to grams and rounds them up to whole packages or pieces.
nonisolated enum ShoppingCalculator {
    /// The foods the plan needs, by name. A main dish counts its portion (leftovers included, since they're
    /// cooked together with the meal they come from); a soup counts its whole batch once, where it's cooked.
    static func lines(for plan: WeekPlan, recipes: [String: ShoppingRecipe], foods: [String: ShoppingFood]) -> [ShoppingLine] {
        var grams: [String: Double] = [:]
        var toTaste: Set<String> = []
        for entry in plan.entries.values {
            var dishes: [(Dish, Double)] = []
            if let recipe = recipes[entry.main.recipeKey] {
                dishes.append((entry.main, entry.main.portion / Double(max(recipe.servings, 1))))
            }
            if let soup = entry.soup, soup.leftoverOf == nil {
                dishes.append((soup, 1))
            }
            for (dish, share) in dishes {
                for ingredient in recipes[dish.recipeKey]?.ingredients ?? [] {
                    guard let food = foods[ingredient.foodKey] else { continue }
                    if ingredient.quantity.unit == .toTaste {
                        toTaste.insert(food.key)
                    } else if let amount = ingredient.quantity.grams(using: food.conversion) {
                        grams[food.key, default: 0] += amount * share
                    }
                }
            }
        }

        let keys = Set(grams.keys).union(toTaste)
        return keys.compactMap { key -> ShoppingLine? in
            guard let food = foods[key] else { return nil }
            let total = grams[key] ?? 0
            var line = ShoppingLine(food: food, grams: total)
            if total > 0 {
                if let package = food.package {
                    line.packages = roundedUp(total / package.grams)
                } else if let gramsPerPiece = food.conversion.gramsPerPiece {
                    // Apples, eggplants or cloves of garlic.
                    line.pieces = roundedUp(total / gramsPerPiece)
                }
            }
            return line
        }
        .sorted { $0.food.name.localizedStandardCompare($1.food.name) == .orderedAscending }
    }

    /// `value` rounded up to a whole number, ignoring the rounding noise of the portions (2.0000001 is 2).
    static func roundedUp(_ value: Double) -> Int {
        max(Int((value - 1e-6).rounded(.up)), 1)
    }
}
