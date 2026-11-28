/// Where each meal of the week is eaten: the grid of the week template (CLAUDE.md, 4.2).
nonisolated struct WeekPattern: Equatable, Codable, Sendable {
    /// Statuses day by day, Monday first, each day with its meals in `MealType` order.
    private var statuses: [SlotStatus]

    /// A pattern where each meal has the status that `status` gives it.
    init(_ status: (Weekday, MealType) -> SlotStatus) {
        statuses = Weekday.allCases.flatMap { day in
            MealType.allCases.map { meal in status(day, meal) }
        }
    }

    /// The proposal to start from: on weekdays lunch and the snack go in the lunch box, and everything else
    /// is eaten at home.
    static let standard = WeekPattern { day, meal in
        !day.isWeekend && (meal == .lunch || meal == .snack) ? .packed : .home
    }

    func status(on day: Weekday, for meal: MealType) -> SlotStatus {
        statuses[Self.index(of: day, meal)]
    }

    mutating func setStatus(_ status: SlotStatus, on day: Weekday, for meal: MealType) {
        statuses[Self.index(of: day, meal)] = status
    }

    /// The statuses of one day, by meal.
    func statuses(on day: Weekday) -> [MealType: SlotStatus] {
        Dictionary(uniqueKeysWithValues: MealType.allCases.map { ($0, status(on: day, for: $0)) })
    }

    /// The statuses as raw values, for storing.
    var rawValues: [String] {
        statuses.map(\.rawValue)
    }

    /// A pattern read back from `rawValues`. Missing or unknown values take the ones of `standard`.
    init(rawValues: [String]) {
        let standard = Self.standard.statuses
        statuses = standard.indices.map { index in
            guard index < rawValues.count else { return standard[index] }
            return SlotStatus(rawValue: rawValues[index]) ?? standard[index]
        }
    }

    // Encoded as its raw values, so stored weeks survive new statuses or meals.

    init(from decoder: Decoder) throws {
        self.init(rawValues: try decoder.singleValueContainer().decode([String].self))
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValues)
    }

    private static func index(of day: Weekday, _ meal: MealType) -> Int {
        day.rawValue * MealType.allCases.count + (MealType.allCases.firstIndex(of: meal) ?? 0)
    }
}
