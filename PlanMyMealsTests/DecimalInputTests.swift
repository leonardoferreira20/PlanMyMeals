import Testing
@testable import PlanMyMeals

struct DecimalInputTests {
    @Test(arguments: [("78,5", 78.5), ("78.5", 78.5), (" 80 ", 80), ("2170", 2170), ("78,", 78)])
    func readsACommaOrAPoint(text: String, number: Double) {
        #expect(DecimalInput.parse(text) == number)
    }

    @Test(arguments: ["", "abc", ","])
    func ignoresTextThatIsntANumber(text: String) {
        #expect(DecimalInput.parse(text) == nil)
    }

    @Test func formatsInPortuguese() {
        #expect(DecimalInput.format(78.5, fractionDigits: 1) == "78,5")
        #expect(DecimalInput.format(78, fractionDigits: 1) == "78")
        #expect(DecimalInput.format(2170, fractionDigits: 0) == "2170")
        #expect(DecimalInput.format(nil, fractionDigits: 0) == "")
    }
}
