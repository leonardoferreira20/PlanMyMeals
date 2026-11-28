/// A supermarket chosen for shopping, as the shopping list sees it.
nonisolated struct StoreChoice: Equatable, Sendable {
    var key: String
    var name: String
    /// Sections bought at this store when there's a choice.
    var sections: Set<StoreSection>
}

/// Which supermarket each item goes to (CLAUDE.md, 4.6): the store preferred for its section, or else
/// the first chosen store. Prices will come later.
nonisolated enum StoreAssignment {
    /// The store for `section` among `stores` (in order), or nil when no store is chosen.
    static func store(for section: StoreSection, among stores: [StoreChoice]) -> StoreChoice? {
        stores.first { $0.sections.contains(section) } ?? stores.first
    }
}

/// What has been done to a week's shopping list: foods bought and items added by hand.
nonisolated struct ShoppingState: Equatable, Codable, Sendable {
    /// Keys of the foods already bought.
    var bought: Set<String> = []
    var extras: [ExtraItem] = []
}

/// Something to buy added by hand, e.g. detergent.
nonisolated struct ExtraItem: Equatable, Identifiable, Codable, Sendable {
    var id: String
    var name: String
    var isBought = false
}
