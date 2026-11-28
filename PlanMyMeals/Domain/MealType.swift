/// The meals of the day, in the order they happen.
nonisolated enum MealType: String, CaseIterable, Codable, Sendable {
    case breakfast
    case lunch
    case snack
    case dinner
    case supper

    /// Name shown in the interface.
    var displayName: String {
        switch self {
        case .breakfast: "Pequeno-almoço"
        case .lunch: "Almoço"
        case .snack: "Lanche"
        case .dinner: "Jantar"
        case .supper: "Ceia"
        }
    }

    /// Position in the day, from 0 for breakfast.
    var order: Int {
        Self.allCases.firstIndex(of: self) ?? 0
    }
}
