import Foundation

/// The dates of the app's weeks, which start on Monday (CLAUDE.md, 7).
nonisolated enum WeekDates {
    /// Monday at the start of the week that has `date`.
    static func start(of date: Date, calendar: Calendar) -> Date {
        var calendar = calendar
        calendar.firstWeekday = 2
        return calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    /// The date of `day` in the week that starts on `start`.
    static func date(of day: Weekday, inWeekStarting start: Date, calendar: Calendar) -> Date {
        calendar.date(byAdding: .day, value: day.rawValue, to: start) ?? start
    }

    /// The day of the week of `date`.
    static func weekday(of date: Date, calendar: Calendar) -> Weekday {
        // Calendar counts from Sunday (1) to Saturday (7).
        Weekday(rawValue: (calendar.component(.weekday, from: date) + 5) % 7) ?? .monday
    }
}
