/// Biological sex, which the Mifflin-St Jeor formula needs.
nonisolated enum Sex: String, CaseIterable, Codable, Sendable {
    case male
    case female

    /// Name shown in the interface.
    var displayName: String {
        switch self {
        case .male: "Masculino"
        case .female: "Feminino"
        }
    }
}

/// How active the days are, as a multiplier of the basal metabolic rate.
nonisolated enum ActivityLevel: String, CaseIterable, Codable, Sendable {
    case sedentary
    case light
    case moderate
    case active
    case veryActive

    /// The usual activity factors for Mifflin-St Jeor.
    var factor: Double {
        switch self {
        case .sedentary: 1.2
        case .light: 1.375
        case .moderate: 1.55
        case .active: 1.725
        case .veryActive: 1.9
        }
    }

    /// Name shown in the interface (it qualifies "atividade").
    var displayName: String {
        switch self {
        case .sedentary: "Sedentária"
        case .light: "Ligeira"
        case .moderate: "Moderada"
        case .active: "Intensa"
        case .veryActive: "Muito intensa"
        }
    }

    /// What the level means, shown under the choice.
    var detail: String {
        switch self {
        case .sedentary: "pouco ou nenhum exercício"
        case .light: "exercício 1 a 3 dias por semana"
        case .moderate: "exercício 3 a 5 dias por semana"
        case .active: "exercício 6 a 7 dias por semana"
        case .veryActive: "treino intenso todos os dias ou trabalho físico"
        }
    }
}

/// What the targets aim for.
nonisolated enum WeightGoal: String, CaseIterable, Codable, Sendable {
    case lose
    case maintain
    case gain

    /// Multiplier of the energy that keeps the weight: a 15 % deficit to lose, a 10 % surplus to gain.
    var energyFactor: Double {
        switch self {
        case .lose: 0.85
        case .maintain: 1
        case .gain: 1.1
        }
    }

    /// Name shown in the interface.
    var displayName: String {
        switch self {
        case .lose: "Perder peso"
        case .maintain: "Manter o peso"
        case .gain: "Ganhar peso"
        }
    }
}

/// The body data the target calculation needs.
nonisolated struct BodyProfile: Equatable, Sendable {
    var sex: Sex
    var age: Int
    var heightCm: Double
    var weightKg: Double
    var activity: ActivityLevel
    var goal: WeightGoal
    /// Grams of protein a day for each kilogram of body weight.
    var proteinPerKg: Double

    /// Whether the values look real: the formula is meant for adults, and values outside these ranges are
    /// most likely typos.
    var isPlausible: Bool {
        (18...100).contains(age)
            && (120...230).contains(heightCm)
            && (35...300).contains(weightKg)
            && (0.8...3.5).contains(proteinPerKg)
    }
}

/// The steps of the target calculation, so the app can show how it got there.
nonisolated struct TargetEstimate: Equatable, Sendable {
    /// Energy spent at rest (Mifflin-St Jeor), in kcal a day.
    var basalKcal: Double
    /// Basal energy times the activity factor: the energy that keeps the weight.
    var maintenanceKcal: Double
    /// Maintenance energy adjusted to the goal and rounded to 10 kcal; protein rounded to the gram.
    var targets: NutritionTargets
}

/// Proposes daily targets from the body data (CLAUDE.md, 4.1). The app only uses them once confirmed.
nonisolated enum TargetCalculator {
    /// Mifflin-St Jeor: 10 × kg + 6.25 × cm − 5 × age, plus 5 for men or minus 161 for women.
    static func basalKcal(sex: Sex, age: Int, heightCm: Double, weightKg: Double) -> Double {
        10 * weightKg + 6.25 * heightCm - 5 * Double(age) + (sex == .male ? 5 : -161)
    }

    static func estimate(for profile: BodyProfile, energyTolerance: Double = 0.05) -> TargetEstimate {
        let basal = basalKcal(sex: profile.sex, age: profile.age, heightCm: profile.heightCm, weightKg: profile.weightKg)
        let maintenance = basal * profile.activity.factor
        let energy = (maintenance * profile.goal.energyFactor / 10).rounded() * 10
        let protein = (profile.weightKg * profile.proteinPerKg).rounded()
        return TargetEstimate(
            basalKcal: basal,
            maintenanceKcal: maintenance,
            targets: NutritionTargets(energyKcal: energy, energyTolerance: energyTolerance, protein: protein)
        )
    }
}
