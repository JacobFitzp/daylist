import Foundation

/// Which weekdays have a list, and how to move between them.
public struct DaySchedule: Equatable {
    public static let everyDay: Set<Int> = Set(1...7)
    public static let weekdaysOnly: Set<Int> = Set(2...6)

    /// 1 is Sunday and 7 is Saturday. Never empty.
    public let weekdays: Set<Int>
    public var calendar: Calendar

    public init(weekdays: Set<Int>, calendar: Calendar = .gregorianLocal) {
        let valid = weekdays.intersection(Self.everyDay)
        self.weekdays = valid.isEmpty ? Self.everyDay : valid
        self.calendar = calendar
    }

    public func includes(_ day: Day) -> Bool {
        weekdays.contains(day.weekday(calendar: calendar))
    }

    /// The day itself if it has a list, otherwise the next one that does.
    public func firstIncluded(onOrAfter day: Day) -> Day {
        var candidate = day
        while !includes(candidate) { candidate = candidate.adding(1, calendar: calendar) }
        return candidate
    }

    public func next(after day: Day) -> Day {
        firstIncluded(onOrAfter: day.adding(1, calendar: calendar))
    }

    public func previous(before day: Day) -> Day {
        var candidate = day.adding(-1, calendar: calendar)
        while !includes(candidate) { candidate = candidate.adding(-1, calendar: calendar) }
        return candidate
    }

    /// The included days of the week that holds `day`, in the calendar's order.
    public func week(containing day: Day) -> [Day] {
        let offset = (day.weekday(calendar: calendar) - calendar.firstWeekday + 7) % 7
        let start = day.adding(-offset, calendar: calendar)
        return (0..<7).map { start.adding($0, calendar: calendar) }.filter(includes)
    }
}
