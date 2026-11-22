/// Where a meal of the week is eaten. Decides whether it is planned and bought for.
nonisolated enum SlotStatus: String, CaseIterable, Codable, Sendable {
    /// Cooked and eaten at home.
    case home
    /// Cooked at home and taken away ("marmita").
    case packed
    /// Eaten out: only an estimate counts towards the day's totals.
    case eatingOut
    /// Not eaten.
    case skipped

    /// Name shown in the interface.
    var displayName: String {
        switch self {
        case .home: "Casa"
        case .packed: "Marmita"
        case .eatingOut: "Fora"
        case .skipped: "Saltar"
        }
    }

    /// Whether the meal is cooked at home, so it gets a recipe and goes into the shopping list.
    var isCookedAtHome: Bool {
        self == .home || self == .packed
    }
}
