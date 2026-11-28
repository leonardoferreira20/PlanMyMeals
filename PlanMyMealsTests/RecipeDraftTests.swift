import Foundation
import SwiftData
import Testing
@testable import PlanMyMeals

struct RecipeDraftTests {
    private let conversions: [String: FoodConversion] = [
        "ovo": FoodConversion(gramsPerPiece: 50),
        "peito-frango": FoodConversion(),
        "sal": FoodConversion(),
    ]

    private func complete() -> RecipeDraft {
        var draft = RecipeDraft()
        draft.name = "Frango com ovo"
        draft.mealTypes = [.dinner, .lunch]
        draft.addIngredient(foodKey: "peito-frango", amount: 300)
        draft.addIngredient(foodKey: "ovo", amount: 2, unit: .piece)
        draft.addIngredient(foodKey: "sal", unit: .toTaste)
        draft.addStep("Grelha o frango.")
        draft.addStep("   ")
        return draft
    }

    @Test func aCompleteDraftCanBeSaved() {
        #expect(complete().problems(conversions: conversions).isEmpty)
    }

    @Test func missingPartsAreListed() {
        var draft = complete()
        draft.name = " "
        draft.mealTypes = []
        draft.ingredients[0].amount = nil
        draft.ingredients[1].unit = .milliliter

        #expect(draft.problems(conversions: conversions).count == 4)
        #expect(RecipeDraft().problems(conversions: conversions).contains("Acrescenta pelo menos um ingrediente."))
    }

    @Test func unitsFollowTheFood() {
        #expect(RecipeDraft.units(for: FoodConversion(gramsPerPiece: 50)) == [.gram, .piece, .toTaste])
        #expect(RecipeDraft.units(for: FoodConversion(gramsPerMilliliter: 0.91)) == [.gram, .milliliter, .toTaste])
    }

    @Test func theSeedUsesTheLibraryFormat() {
        let seed = complete().seed(key: "minha-1")

        #expect(seed.key == "minha-1")
        #expect(seed.mealTypes == [.lunch, .dinner])
        #expect(seed.ingredients.last == RecipeSeed.Ingredient(food: "sal", amount: nil, unit: .toTaste))
        #expect(seed.steps == ["Grelha o frango."])
        #expect(RecipeDraft(seed).seed(key: "minha-1") == seed)
    }

    @Test func nutritionIsComputedWhileEditing() {
        let foods: [String: (nutrition: NutritionFacts?, conversion: FoodConversion)] = [
            "peito-frango": (NutritionFacts(energyKcal: 110, protein: 23), FoodConversion()),
            "ovo": (NutritionFacts(energyKcal: 150, protein: 12.5), FoodConversion(gramsPerPiece: 50)),
            "sal": (nil, FoodConversion()),
        ]
        var draft = complete()
        draft.servings = 2

        // 330 + 150 kcal and 69 + 12.5 g, split in two.
        #expect(draft.nutritionPerServing(foods: foods) == NutritionFacts(energyKcal: 240, protein: 40.75))

        draft.ingredients[0].amount = nil
        #expect(draft.nutritionPerServing(foods: foods) == nil)
    }
}

@MainActor
struct RecipeSavingTests {
    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }

    init() throws {
        container = try ModelContainer(
            for: Food.self, Recipe.self, RecipeIngredient.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        try FoodSeedImporter.importBundledFoods(into: container.mainContext)
        try RecipeSeedImporter.importBundledRecipes(into: container.mainContext)
    }

    private func libraryRecipe(_ key: String) throws -> Recipe {
        try #require(try context.fetch(FetchDescriptor<Recipe>(predicate: #Predicate { $0.key == key })).first)
    }

    @Test func aCopyOfALibraryRecipeIsMineAndSurvivesTheNextLaunch() throws {
        let original = try libraryRecipe("frango-grelhado-arroz-brocolos")
        var draft = original.draft(asCopy: true)
        draft.ingredients.removeAll { $0.foodKey == "brocolos" }

        let copy = try Recipe.save(draft, into: nil, context: context)
        try RecipeSeedImporter.importBundledRecipes(into: context)

        #expect(copy.name == "Frango grelhado com arroz e brócolos (cópia)")
        #expect(!copy.isLibrary)
        #expect(copy.key.hasPrefix("minha-"))
        #expect(!copy.sortedIngredients.contains { $0.food?.key == "brocolos" })
        #expect(copy.nutritionPerServing != nil)
        // The library recipe is untouched.
        #expect(original.sortedIngredients.contains { $0.food?.key == "brocolos" })
        #expect(try context.fetchCount(FetchDescriptor<Recipe>()) == 55)
    }

    @Test func editingMyRecipeChangesItInPlace() throws {
        var draft = RecipeDraft()
        draft.name = "Ovos"
        draft.mealTypes = [.breakfast]
        draft.addIngredient(foodKey: "ovo", amount: 2, unit: .piece)
        let recipe = try Recipe.save(draft, into: nil, context: context)

        var edited = recipe.draft(asCopy: false)
        edited.name = "Ovos mexidos"
        edited.ingredients[0].amount = 3
        try Recipe.save(edited, into: recipe, context: context)

        #expect(recipe.name == "Ovos mexidos")
        #expect(recipe.sortedIngredients.first?.quantity == Quantity(amount: 3, unit: .piece))
        #expect(try context.fetchCount(FetchDescriptor<Recipe>(predicate: #Predicate { !$0.isLibrary })) == 1)
    }

    @Test func myRecipesCanBePlanned() throws {
        var draft = RecipeDraft()
        draft.name = "Ovos"
        draft.mealTypes = [.breakfast]
        draft.addIngredient(foodKey: "ovo", amount: 3, unit: .piece)
        let recipe = try Recipe.save(draft, into: nil, context: context)

        #expect(recipe.planRecipe?.mealTypes == [.breakfast])
        #expect(recipe.planRecipe?.proteinSource == "ovo")
    }
}
