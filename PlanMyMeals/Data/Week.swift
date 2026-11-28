import Foundation
import SwiftData

/// A planned week, stored as a `PlannedWeek` in JSON: the plan is read and changed as a whole, by the plan
/// screen, so one value is simpler than a model per meal.
@Model
final class Week {
    /// Monday at 00:00 of the week (`WeekDates.start(of:calendar:)`).
    var startDate: Date = Date.distantPast
    /// The `PlannedWeek`, as JSON.
    var stateData: Data = Data()

    init(startDate: Date, state: PlannedWeek) {
        self.startDate = startDate
        self.state = state
    }

    /// The planned week, or nil if it can't be read.
    var state: PlannedWeek? {
        get { try? JSONDecoder().decode(PlannedWeek.self, from: stateData) }
        set {
            guard let newValue, let data = try? JSONEncoder().encode(newValue) else { return }
            stateData = data
        }
    }
}
