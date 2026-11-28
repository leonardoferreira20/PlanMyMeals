import Testing
@testable import PlanMyMeals

struct ShoppingCalculatorTests {
    private let foods: [String: ShoppingFood] = [
        "peito-frango": ShoppingFood(key: "peito-frango", name: "Peito de frango", section: .butcher, conversion: FoodConversion(),
                                     package: FoodPackage(grams: 500, name: "embalagem")),
        "ovo": ShoppingFood(key: "ovo", name: "Ovo", section: .dairyAndEggs, conversion: FoodConversion(gramsPerPiece: 50),
                            package: FoodPackage(grams: 300, name: "caixa")),
        "maca": ShoppingFood(key: "maca", name: "Maçã", section: .produce, conversion: FoodConversion(gramsPerPiece: 150)),
        "alface": ShoppingFood(key: "alface", name: "Alface", section: .produce, conversion: FoodConversion()),
        "azeite": ShoppingFood(key: "azeite", name: "Azeite", section: .pantry, conversion: FoodConversion(gramsPerMilliliter: 0.91),
                               package: FoodPackage(grams: 680, name: "garrafa")),
        "sal": ShoppingFood(key: "sal", name: "Sal", section: .pantry, conversion: FoodConversion()),
        "batata": ShoppingFood(key: "batata", name: "Batata", section: .produce, conversion: FoodConversion()),
    ]
    private let recipes: [String: ShoppingRecipe] = [
        // 300 g of chicken, 2 eggs, 100 g of lettuce, 10 ml of olive oil and salt, for 2 servings.
        "frango": ShoppingRecipe(key: "frango", servings: 2, ingredients: [
            ShoppingIngredient(foodKey: "peito-frango", quantity: Quantity(amount: 300, unit: .gram)),
            ShoppingIngredient(foodKey: "ovo", quantity: Quantity(amount: 2, unit: .piece)),
            ShoppingIngredient(foodKey: "alface", quantity: Quantity(amount: 100, unit: .gram)),
            ShoppingIngredient(foodKey: "azeite", quantity: Quantity(amount: 10, unit: .milliliter)),
            ShoppingIngredient(foodKey: "sal", quantity: Quantity(amount: 0, unit: .toTaste)),
        ]),
        "maca": ShoppingRecipe(key: "maca", servings: 1, ingredients: [
            ShoppingIngredient(foodKey: "maca", quantity: Quantity(amount: 1, unit: .piece)),
        ]),
        // A batch of 6 servings with 600 g of potatoes.
        "sopa": ShoppingRecipe(key: "sopa", servings: 6, ingredients: [
            ShoppingIngredient(foodKey: "batata", quantity: Quantity(amount: 600, unit: .gram)),
        ]),
    ]

    private func line(_ key: String, in lines: [ShoppingLine]) -> ShoppingLine? {
        lines.first { $0.food.key == key }
    }

    @Test func dishesCountTheirPortionsAndLeftoversTheirs() throws {
        let monday = MealSlotKey(day: .monday, meal: .dinner)
        var plan = WeekPlan()
        plan.entries[monday] = MealPlanEntry(main: Dish(recipeKey: "frango", portion: 1))
        plan.entries[MealSlotKey(day: .tuesday, meal: .lunch)] = MealPlanEntry(main: Dish(recipeKey: "frango", portion: 1.5, leftoverOf: monday))

        let lines = ShoppingCalculator.lines(for: plan, recipes: recipes, foods: foods)

        // 2.5 servings: 375 g of chicken in 1 package, 2.5 eggs in 1 box, 125 g of lettuce, 12.5 ml of oil.
        let chicken = try #require(line("peito-frango", in: lines))
        #expect(chicken.grams == 375)
        #expect(chicken.packages == 1)
        #expect(line("ovo", in: lines)?.grams == 125)
        #expect(line("ovo", in: lines)?.packages == 1)
        #expect(line("alface", in: lines)?.grams == 125)
        #expect(line("alface", in: lines)?.packages == nil)
        #expect(abs((line("azeite", in: lines)?.grams ?? 0) - 11.375) < 0.001)
        #expect(line("sal", in: lines)?.isToTasteOnly == true)
    }

    @Test func packagesAndPiecesAreRoundedUp() {
        var plan = WeekPlan()
        for (index, day) in Weekday.allCases.prefix(4).enumerated() {
            plan.entries[MealSlotKey(day: day, meal: .dinner)] = MealPlanEntry(main: Dish(recipeKey: "frango", portion: 2))
            plan.entries[MealSlotKey(day: day, meal: .snack)] = MealPlanEntry(main: Dish(recipeKey: "maca", portion: index == 0 ? 1.5 : 1))
        }

        let lines = ShoppingCalculator.lines(for: plan, recipes: recipes, foods: foods)

        // 4 × 300 g = 1200 g of chicken: 3 packages of 500 g. 4.5 apples: 5.
        #expect(line("peito-frango", in: lines)?.packages == 3)
        #expect(line("maca", in: lines)?.pieces == 5)
    }

    @Test func soupsCountTheirWholeBatchOnce() {
        let monday = MealSlotKey(day: .monday, meal: .dinner)
        var plan = WeekPlan()
        plan.entries[monday] = MealPlanEntry(main: Dish(recipeKey: "maca", portion: 1), soup: Dish(recipeKey: "sopa", portion: 1))
        plan.entries[MealSlotKey(day: .tuesday, meal: .dinner)] = MealPlanEntry(
            main: Dish(recipeKey: "maca", portion: 1),
            soup: Dish(recipeKey: "sopa", portion: 1, leftoverOf: monday)
        )

        let lines = ShoppingCalculator.lines(for: plan, recipes: recipes, foods: foods)

        #expect(line("batata", in: lines)?.grams == 600)
    }

    @Test func packageNamesAgreeWithTheCount() {
        #expect(FoodPackage(grams: 240, name: "lata").name(for: 1) == "lata")
        #expect(FoodPackage(grams: 240, name: "lata").name(for: 2) == "latas")
        #expect(FoodPackage(grams: 500, name: "embalagem").name(for: 3) == "embalagens")
        #expect(FoodPackage(grams: 500, name: "pão").name(for: 2) == "pães")
    }

    @Test func itemsGoToTheStoreChosenForTheirSection() {
        let continente = StoreChoice(key: "continente", name: "Continente", sections: [])
        let talho = StoreChoice(key: "outro", name: "Talho", sections: [.butcher])

        #expect(StoreAssignment.store(for: .butcher, among: [continente, talho])?.key == "outro")
        #expect(StoreAssignment.store(for: .produce, among: [continente, talho])?.key == "continente")
        #expect(StoreAssignment.store(for: .produce, among: []) == nil)
    }
}
