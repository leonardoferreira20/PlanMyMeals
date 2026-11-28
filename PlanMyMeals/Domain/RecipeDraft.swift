/// A recipe being written or changed in the app, before it's saved (CLAUDE.md, 4.3: my own recipes).
nonisolated struct RecipeDraft: Equatable, Sendable {
    /// One ingredient line being edited.
    nonisolated struct Ingredient: Equatable, Identifiable, Sendable {
        var id: Int
        var foodKey: String
        /// nil while not typed; ignored for "q.b.".
        var amount: Double?
        var unit: MeasureUnit
    }

    nonisolated struct Step: Equatable, Identifiable, Sendable {
        var id: Int
        var text: String
    }

    var name = ""
    var category: RecipeCategory = .other
    var mealTypes: Set<MealType> = []
    var servings = 2
    var prepMinutes = 20
    var packable = false
    var fridgeDays = 0
    var freezable = false
    var ingredients: [Ingredient] = []
    var steps: [Step] = []
    private var nextID = 0

    init() {}

    /// A draft with the values of `seed`, e.g. to duplicate a library recipe.
    init(_ seed: RecipeSeed) {
        name = seed.name
        category = seed.category
        mealTypes = Set(seed.mealTypes)
        servings = seed.servings
        prepMinutes = seed.prepMinutes
        packable = seed.packable
        fridgeDays = seed.fridgeDays
        freezable = seed.freezable
        for ingredient in seed.ingredients {
            addIngredient(foodKey: ingredient.food, amount: ingredient.amount, unit: ingredient.unit)
        }
        for step in seed.steps {
            addStep(step)
        }
    }

    mutating func addIngredient(foodKey: String, amount: Double? = nil, unit: MeasureUnit = .gram) {
        ingredients.append(Ingredient(id: nextID, foodKey: foodKey, amount: amount, unit: unit))
        nextID += 1
    }

    mutating func addStep(_ text: String = "") {
        steps.append(Step(id: nextID, text: text))
        nextID += 1
    }

    /// What still has to be filled in before saving, in the interface's words; empty when it can be saved.
    func problems(conversions: [String: FoodConversion]) -> [String] {
        var problems: [String] = []
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            problems.append("Falta o nome.")
        }
        if mealTypes.isEmpty {
            problems.append("Escolhe pelo menos uma refeição.")
        }
        if ingredients.isEmpty {
            problems.append("Acrescenta pelo menos um ingrediente.")
        }
        if ingredients.contains(where: { $0.unit != .toTaste && ($0.amount ?? 0) <= 0 }) {
            problems.append("Há ingredientes sem quantidade.")
        }
        if ingredients.contains(where: { !Self.canConvert($0, conversions[$0.foodKey]) }) {
            problems.append("Há ingredientes numa unidade que esse alimento não tem.")
        }
        return problems
    }

    /// The units `conversion` can turn into grams, "q.b." included.
    static func units(for conversion: FoodConversion?) -> [MeasureUnit] {
        var units: [MeasureUnit] = [.gram]
        if conversion?.gramsPerPiece != nil {
            units.append(.piece)
        }
        if conversion?.gramsPerMilliliter != nil {
            units.append(.milliliter)
        }
        units.append(.toTaste)
        return units
    }

    private static func canConvert(_ ingredient: Ingredient, _ conversion: FoodConversion?) -> Bool {
        units(for: conversion).contains(ingredient.unit)
    }

    /// The draft as a recipe of the library's JSON format, with `key`. Steps left blank are dropped.
    func seed(key: String) -> RecipeSeed {
        RecipeSeed(
            key: key,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            category: category,
            mealTypes: MealType.allCases.filter { mealTypes.contains($0) },
            servings: max(servings, 1),
            prepMinutes: max(prepMinutes, 0),
            packable: packable,
            fridgeDays: max(fridgeDays, 0),
            freezable: freezable,
            ingredients: ingredients.map { ingredient in
                RecipeSeed.Ingredient(
                    food: ingredient.foodKey,
                    amount: ingredient.unit == .toTaste ? nil : ingredient.amount,
                    unit: ingredient.unit
                )
            },
            steps: steps
                .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        )
    }

    /// Nutrition of one serving, or nil while an ingredient has no amount, no data or no conversion.
    func nutritionPerServing(foods: [String: (nutrition: NutritionFacts?, conversion: FoodConversion)]) -> NutritionFacts? {
        let inputs = ingredients.map { ingredient in
            let food = foods[ingredient.foodKey]
            return IngredientInput(
                nutritionPer100g: food?.nutrition,
                conversion: food?.conversion ?? FoodConversion(),
                quantity: Quantity(amount: ingredient.amount ?? (ingredient.unit == .toTaste ? 0 : -1), unit: ingredient.unit)
            )
        }
        guard !inputs.isEmpty, !inputs.contains(where: { $0.quantity.amount < 0 }) else { return nil }
        return NutritionCalculator.nutritionPerServing(of: inputs, servings: servings)
    }
}
