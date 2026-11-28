/// Groups of the recipe library, in the order the app lists them.
///
/// Soups are starters: they go with lunch or dinner on top of the main dish (CLAUDE.md, 4.4).
nonisolated enum RecipeCategory: String, CaseIterable, Codable, Sendable {
    case breakfast
    case snack
    case poultry
    case beefAndPork
    case fishAndSeafood
    case eggsAndVegetarian
    case salad
    case soup
    case other

    /// Name shown in the interface.
    var displayName: String {
        switch self {
        case .breakfast: "Pequenos-almoços"
        case .snack: "Lanches e ceias"
        case .poultry: "Frango e peru"
        case .beefAndPork: "Vaca e porco"
        case .fishAndSeafood: "Peixe e marisco"
        case .eggsAndVegetarian: "Ovos e vegetarianos"
        case .salad: "Saladas frias"
        case .soup: "Sopas"
        case .other: "Outras"
        }
    }
}
