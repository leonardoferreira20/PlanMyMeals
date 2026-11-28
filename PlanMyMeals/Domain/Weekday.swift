/// The days of the week, starting on Monday like the app's weeks (CLAUDE.md, 7).
nonisolated enum Weekday: Int, CaseIterable, Codable, Sendable {
    case monday
    case tuesday
    case wednesday
    case thursday
    case friday
    case saturday
    case sunday

    var isWeekend: Bool {
        self == .saturday || self == .sunday
    }

    /// Name shown in the interface.
    var displayName: String {
        switch self {
        case .monday: "Segunda-feira"
        case .tuesday: "Terça-feira"
        case .wednesday: "Quarta-feira"
        case .thursday: "Quinta-feira"
        case .friday: "Sexta-feira"
        case .saturday: "Sábado"
        case .sunday: "Domingo"
        }
    }

    /// Name without "-feira", for headings.
    var mediumName: String {
        switch self {
        case .monday: "Segunda"
        case .tuesday: "Terça"
        case .wednesday: "Quarta"
        case .thursday: "Quinta"
        case .friday: "Sexta"
        case .saturday: "Sábado"
        case .sunday: "Domingo"
        }
    }

    /// Short name for tight spaces.
    var shortName: String {
        switch self {
        case .monday: "Seg"
        case .tuesday: "Ter"
        case .wednesday: "Qua"
        case .thursday: "Qui"
        case .friday: "Sex"
        case .saturday: "Sáb"
        case .sunday: "Dom"
        }
    }
}
