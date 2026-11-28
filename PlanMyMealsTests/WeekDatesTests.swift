import Foundation
import Testing
@testable import PlanMyMeals

struct WeekDatesTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Lisbon")!
        return calendar
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    @Test(arguments: [(26, 23), (29, 23), (23, 23), (30, 30)])
    func weeksStartOnMonday(dayOfNovember: Int, monday: Int) {
        #expect(WeekDates.start(of: date(2026, 11, dayOfNovember), calendar: calendar) == date(2026, 11, monday, hour: 0))
    }

    @Test func daysOfTheWeekFollowFromMonday() {
        let monday = date(2026, 11, 23, hour: 0)

        #expect(WeekDates.date(of: .sunday, inWeekStarting: monday, calendar: calendar) == date(2026, 11, 29, hour: 0))
        #expect(WeekDates.weekday(of: date(2026, 11, 22), calendar: calendar) == .sunday)
        #expect(WeekDates.weekday(of: date(2026, 11, 23), calendar: calendar) == .monday)
        #expect(WeekDates.weekday(of: date(2026, 11, 28), calendar: calendar) == .saturday)
    }
}
