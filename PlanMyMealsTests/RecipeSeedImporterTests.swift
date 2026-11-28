import Foundation
import SwiftData
import Testing
@testable import PlanMyMeals

@MainActor
struct RecipeSeedImporterTests {
    private let container: ModelContainer

    init() throws {
        container = try ModelContainer(
            for: Food.self, Recipe.self, RecipeIngredient.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        context.insert(Food(
            key: "ovo",
            name: "Ovo",
            nutritionPer100g: NutritionFacts(energyKcal: 143, protein: 12.6),
            conversion: FoodConversion(gramsPerPiece: 50)
        ))
        context.insert(Food(
            key: "pao-mistura",
            name: "Pão de mistura",
            nutritionPer100g: NutritionFacts(energyKcal: 250, protein: 8),
            conversion: FoodConversion(gramsPerPiece: 35)
        ))
        context.insert(Food(key: "sal", name: "Sal", nutritionPer100g: .zero))
        try context.save()
    }

    private var context: ModelContext { container.mainContext }

    /// Scrambled eggs on toast, in the library's JSON format.
    private func seedFile(name: String = "Ovos mexidos com torrada", eggs: Int = 2) throws -> RecipeSeedFile {
        let json = """
            {
              "recipes": [
                {
                  "key": "ovos-mexidos-torrada",
                  "name": "\(name)",
                  "category": "breakfast",
                  "mealTypes": ["breakfast"],
                  "servings": 1,
                  "prepMinutes": 10,
                  "packable": false,
                  "fridgeDays": 0,
                  "freezable": false,
                  "ingredients": [
                    {"food": "ovo", "amount": \(eggs), "unit": "piece"},
                    {"food": "pao-mistura", "amount": 2, "unit": "piece"},
                    {"food": "sal", "unit": "toTaste"}
                  ],
                  "steps": ["Bate os ovos.", "Mexe-os em lume brando e serve com o pão torrado."]
                }
              ]
            }
            """
        return try RecipeSeedFile.decode(from: Data(json.utf8))
    }

    private func recipes() throws -> [Recipe] {
        try context.fetch(FetchDescriptor<Recipe>())
    }

    @Test func insertsTheRecipesLinkedToTheirFoods() throws {
        try RecipeSeedImporter.importRecipes(from: seedFile(), into: context)

        let recipe = try #require(try recipes().first)
        #expect(try recipes().count == 1)
        #expect(recipe.isLibrary)
        #expect(recipe.category == .breakfast)
        #expect(recipe.mealTypes == [.breakfast])
        #expect(recipe.steps.count == 2)
        #expect(recipe.sortedIngredients.map { $0.food?.key } == ["ovo", "pao-mistura", "sal"])
        #expect(recipe.sortedIngredients.last?.quantity == Quantity(amount: 0, unit: .toTaste))
        // 2 eggs of 50 g (143 kcal, 12.6 g) and 2 slices of 35 g (175 kcal, 5.6 g).
        #expect(recipe.nutritionPerServing == NutritionFacts(energyKcal: 318, protein: 18.2))
    }

    @Test func importingAgainUpdatesInsteadOfDuplicating() throws {
        try RecipeSeedImporter.importRecipes(from: seedFile(), into: context)
        try RecipeSeedImporter.importRecipes(from: seedFile(name: "Ovos mexidos", eggs: 3), into: context)

        let recipe = try #require(try recipes().first)
        #expect(try recipes().count == 1)
        #expect(recipe.name == "Ovos mexidos")
        #expect(recipe.sortedIngredients.first?.quantity == Quantity(amount: 3, unit: .piece))
        // The old ingredient lines are deleted, not left behind.
        #expect(try context.fetchCount(FetchDescriptor<RecipeIngredient>()) == 3)
    }

    @Test func anUnchangedLibrarySavesNothing() throws {
        #expect(try RecipeSeedImporter.importRecipes(from: seedFile(), into: context))
        #expect(try !RecipeSeedImporter.importRecipes(from: seedFile(), into: context))
    }

    @Test func unknownFoodsStopTheImport() throws {
        var file = try seedFile()
        file.recipes[0].ingredients.append(RecipeSeed.Ingredient(food: "manteiga", amount: 5, unit: .gram))

        #expect(throws: RecipeSeedImporter.ImportError.unknownFoods(["manteiga"])) {
            try RecipeSeedImporter.importRecipes(from: file, into: context)
        }
        #expect(try recipes().isEmpty)
    }

    @Test func recipesThatLeftTheLibraryAreDeleted() throws {
        let old = Recipe(key: "receita-antiga", name: "Receita antiga", servings: 1)
        old.isLibrary = true
        context.insert(old)

        try RecipeSeedImporter.importRecipes(from: seedFile(), into: context)

        #expect(try recipes().map(\.key) == ["ovos-mexidos-torrada"])
    }

    @Test func recipesOutsideTheLibraryAreKept() throws {
        context.insert(Recipe(key: "a-minha-omelete", name: "A minha omelete", servings: 1))

        try RecipeSeedImporter.importRecipes(from: seedFile(), into: context)

        let mine = try #require(try recipes().first { $0.key == "a-minha-omelete" })
        #expect(!mine.isLibrary)
        #expect(try recipes().count == 2)
    }
}
