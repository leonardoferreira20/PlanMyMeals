/// Supermarket section where a food is usually found. Groups the food base and the shopping list.
///
/// The cases follow the usual way through a Portuguese supermarket.
nonisolated enum StoreSection: String, CaseIterable, Codable, Sendable {
    case produce
    case butcher
    case fishmonger
    case deli
    case dairyAndEggs
    case bakery
    case pantry
    case frozen
    case other

    /// Name shown in the interface.
    var displayName: String {
        switch self {
        case .produce: "Frutas e legumes"
        case .butcher: "Talho"
        case .fishmonger: "Peixaria"
        case .deli: "Charcutaria e queijos"
        case .dairyAndEggs: "Laticínios e ovos"
        case .bakery: "Padaria"
        case .pantry: "Mercearia"
        case .frozen: "Congelados"
        case .other: "Outros"
        }
    }
}
