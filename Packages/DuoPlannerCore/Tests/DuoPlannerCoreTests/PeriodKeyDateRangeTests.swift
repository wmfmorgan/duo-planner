import Foundation
import Testing
@testable import DuoPlannerCore

private var gmtCalendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone.gmt
    return calendar
}

@Test func dayPeriodKeyDateIntervalCoversOneLocalDay() throws {
    let day = try #require(PeriodKey(rawValue: "2026-04-15"))
    let range = try #require(day.dateInterval(calendar: gmtCalendar))
    let start = try #require(gmtCalendar.date(from: DateComponents(year: 2026, month: 4, day: 15)))
    let end = try #require(gmtCalendar.date(from: DateComponents(year: 2026, month: 4, day: 16)))
    #expect(range.start == start)
    #expect(range.end == end)
    #expect(day.containedDays(calendar: gmtCalendar).isEmpty)
}

@Test func weekPeriodKeyListsMondayThroughSundayAndSpansSevenDays() throws {
    let week = try #require(PeriodKey(rawValue: "2026-W16"))
    let days = week.containedDays(calendar: gmtCalendar)
    #expect(days.map(\.rawValue) == [
        "2026-04-13", "2026-04-14", "2026-04-15", "2026-04-16",
        "2026-04-17", "2026-04-18", "2026-04-19",
    ])
    let range = try #require(week.dateInterval(calendar: gmtCalendar))
    let start = try #require(gmtCalendar.date(from: DateComponents(year: 2026, month: 4, day: 13)))
    let end = try #require(gmtCalendar.date(from: DateComponents(year: 2026, month: 4, day: 20)))
    #expect(range.start == start)
    #expect(range.end == end)
}

@Test func isoWeekCrossingMonthAndYearBoundaries() throws {
    let week14 = try #require(PeriodKey(rawValue: "2026-W14"))
    #expect(week14.containedDays(calendar: gmtCalendar).map(\.rawValue).first == "2026-03-30")
    #expect(week14.containedDays(calendar: gmtCalendar).map(\.rawValue).last == "2026-04-05")

    let week01 = try #require(PeriodKey(rawValue: "2026-W01"))
    #expect(week01.containedDays(calendar: gmtCalendar).map(\.rawValue) == [
        "2025-12-29", "2025-12-30", "2025-12-31", "2026-01-01",
        "2026-01-02", "2026-01-03", "2026-01-04",
    ])
}

@Test func dayContainingInstantDependsOnTimeZone() throws {
    let instant = try #require(ISO8601DateFormatter().date(from: "2026-04-15T02:00:00Z"))
    let losAngeles = try #require(TimeZone(identifier: "America/Los_Angeles"))
    #expect(PeriodKey.day(containing: instant, timeZone: .gmt).rawValue == "2026-04-15")
    #expect(PeriodKey.day(containing: instant, timeZone: losAngeles).rawValue == "2026-04-14")
    #expect(PeriodKey.day(containing: instant, timeZone: losAngeles).level == .day)
}

@Test func dayContainingZeroPadsMonthAndDay() throws {
    let instant = try #require(ISO8601DateFormatter().date(from: "2026-01-05T12:00:00Z"))
    #expect(PeriodKey.day(containing: instant, timeZone: .gmt).rawValue == "2026-01-05")
}

@Test func containedDaysFor9999W52DropsDaysBeyondRepresentableYear() throws {
    let week = try #require(PeriodKey(rawValue: "9999-W52"))
    let days = week.containedDays(calendar: gmtCalendar)
    #expect(days.map(\.rawValue) == [
        "9999-12-27", "9999-12-28", "9999-12-29", "9999-12-30", "9999-12-31",
    ])
    #expect(days.allSatisfy { $0.rawValue.hasPrefix("9999-") })
}

@Test func nonDayWeekLevelsHaveNoDateInterval() throws {
    #expect(PeriodKey.life.dateInterval(calendar: gmtCalendar) == nil)
    #expect(try #require(PeriodKey(rawValue: "2026")).dateInterval(calendar: gmtCalendar) == nil)
    #expect(try #require(PeriodKey(rawValue: "2026-Q2")).dateInterval(calendar: gmtCalendar) == nil)
    #expect(try #require(PeriodKey(rawValue: "2026-04")).dateInterval(calendar: gmtCalendar) == nil)
}
