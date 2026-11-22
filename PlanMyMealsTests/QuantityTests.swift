import Testing
@testable import PlanMyMeals

struct QuantityTests {
    private let egg = FoodConversion(gramsPerPiece: 50)
    private let oliveOil = FoodConversion(gramsPerMilliliter: 0.92)

    @Test func gramsAreUsedAsTheyAre() {
        #expect(Quantity(amount: 150, unit: .gram).grams(using: FoodConversion()) == 150)
    }

    @Test func piecesUseTheWeightOfOnePiece() {
        #expect(Quantity(amount: 3, unit: .piece).grams(using: egg) == 150)
    }

    @Test func millilitresUseTheDensity() throws {
        let grams = try #require(Quantity(amount: 10, unit: .milliliter).grams(using: oliveOil))

        #expect(abs(grams - 9.2) < 0.000_001)
    }

    @Test func missingConversionGivesNoGrams() {
        #expect(Quantity(amount: 2, unit: .piece).grams(using: oliveOil) == nil)
        #expect(Quantity(amount: 100, unit: .milliliter).grams(using: egg) == nil)
    }

    @Test func toTasteCountsAsZeroGrams() {
        #expect(Quantity(amount: 0, unit: .toTaste).grams(using: FoodConversion()) == 0)
    }
}
