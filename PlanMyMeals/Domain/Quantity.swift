/// Units used in recipes and shopping lists.
nonisolated enum MeasureUnit: String, CaseIterable, Codable, Sendable {
    case gram
    case milliliter
    case piece
    /// "q.b." (quanto baste), for salt and spices: no amount and no nutrition.
    case toTaste

    /// Symbol shown in the interface.
    var symbol: String {
        switch self {
        case .gram: "g"
        case .milliliter: "ml"
        case .piece: "un"
        case .toTaste: "q.b."
        }
    }
}

/// How to turn millilitres or pieces of a food into grams.
nonisolated struct FoodConversion: Equatable, Codable, Sendable {
    /// Edible grams in one piece, e.g. about 50 g for a medium egg.
    var gramsPerPiece: Double?
    /// Grams per millilitre, e.g. about 0.92 for olive oil.
    var gramsPerMilliliter: Double?

    init(gramsPerPiece: Double? = nil, gramsPerMilliliter: Double? = nil) {
        self.gramsPerPiece = gramsPerPiece
        self.gramsPerMilliliter = gramsPerMilliliter
    }
}

/// An amount of a food in a given unit.
nonisolated struct Quantity: Equatable, Codable, Sendable {
    var amount: Double
    var unit: MeasureUnit

    /// The amount in grams, or `nil` when the food has no conversion for this unit.
    /// "q.b." counts as zero grams.
    func grams(using conversion: FoodConversion) -> Double? {
        switch unit {
        case .gram: amount
        case .milliliter: conversion.gramsPerMilliliter.map { amount * $0 }
        case .piece: conversion.gramsPerPiece.map { amount * $0 }
        case .toTaste: 0
        }
    }
}
