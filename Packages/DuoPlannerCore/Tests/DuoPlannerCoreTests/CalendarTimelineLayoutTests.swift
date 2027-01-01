import Foundation
import Testing
@testable import DuoPlannerCore

private let gmt: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
}()

private let dayStart = Date(timeIntervalSince1970: 1_776_211_200) // 2026-04-15 00:00:00 GMT
private let day = DateInterval(start: dayStart, duration: 86_400)

private func timed(
    _ id: String,
    startHour: Double,
    endHour: Double,
    allDay: Bool = false
) -> CalendarEventItem {
    CalendarEventItem(
        id: id,
        title: id,
        start: dayStart.addingTimeInterval(startHour * 3_600),
        end: dayStart.addingTimeInterval(endHour * 3_600),
        isAllDay: allDay
    )
}

@Test func calendarEventItemDefaultsLeaveNameAndColorNil() {
    let item = CalendarEventItem(id: "a", title: "A", start: dayStart, end: dayStart.addingTimeInterval(60))
    #expect(item.calendarName == nil)
    #expect(item.calendarColor == nil)
}

@Test func defaultHourRangeIsSevenAMToEightPMWhenEventsFitInside() {
    let range = CalendarTimelineLayout.hourRange(events: [timed("in", startHour: 9, endHour: 10)], day: day, calendar: gmt)
    #expect(range.startHour == 7)
    #expect(range.endHour == 20)
    #expect(range.hourCount == 13)
}

@Test func earlyAndLateTimedEventsExtendHourRangeToWholeHours() {
    let early = timed("early", startHour: 6.25, endHour: 6.5)
    let late = timed("late", startHour: 20, endHour: 20.25)
    let range = CalendarTimelineLayout.hourRange(events: [early, late], day: day, calendar: gmt)
    #expect(range.startHour == 6)
    #expect(range.endHour == 21)
}

@Test func eventEndingExactlyAtEightPMDoesNotExtendRange() {
    let range = CalendarTimelineLayout.hourRange(
        events: [timed("edge", startHour: 19, endHour: 20)],
        day: day,
        calendar: gmt
    )
    #expect(range.endHour == 20)
}

@Test func midnightCrossingEventsClipToTheLocalDayAndOutsideEventsDrop() {
    let overnight = CalendarEventItem(
        id: "overnight",
        title: "overnight",
        start: dayStart.addingTimeInterval(-3_600),
        end: dayStart.addingTimeInterval(3_600)
    )
    let clipped = CalendarTimelineLayout.clip(overnight, to: day)
    #expect(clipped?.start == dayStart)
    #expect(clipped?.end == dayStart.addingTimeInterval(3_600))
    let nextDay = CalendarEventItem(
        id: "next",
        title: "next",
        start: day.end,
        end: day.end.addingTimeInterval(3_600)
    )
    #expect(CalendarTimelineLayout.clip(nextDay, to: day) == nil)
}

@Test func allDayEventsDoNotExtendTheHourRange() {
    let range = CalendarTimelineLayout.hourRange(
        events: [timed("all-day", startHour: 0, endHour: 24, allDay: true)],
        day: day,
        calendar: gmt
    )
    #expect(range.startHour == 7)
    #expect(range.endHour == 20)
}

@Test func timedPlacementUsesFiftySixPointHours() {
    let events = [timed("meet", startHour: 9, endHour: 10.5)]
    let range = CalendarTimelineLayout.hourRange(events: events, day: day, calendar: gmt)
    let placed = CalendarTimelineLayout.placements(events: events, day: day, range: range)
    #expect(placed.count == 1)
    #expect(placed[0].y == 2 * 56)
    #expect(placed[0].height == 1.5 * 56)
}

@Test func nowLineOffsetIsHiddenOutsideTheDisplayedRange() {
    let range = CalendarTimelineLayout.hourRange(events: [], day: day, calendar: gmt)
    #expect(CalendarTimelineLayout.nowOffset(now: dayStart.addingTimeInterval(6.9 * 3_600), range: range) == nil)
    #expect(CalendarTimelineLayout.nowOffset(now: dayStart.addingTimeInterval(7 * 3_600), range: range) == 0)
    #expect(CalendarTimelineLayout.nowOffset(now: dayStart.addingTimeInterval(19 * 3_600 + 59 * 60), range: range) != nil)
    #expect(CalendarTimelineLayout.nowOffset(now: dayStart.addingTimeInterval(20 * 3_600), range: range) == nil)
}

@Test func openingScrollsToNowOnlyWhenAuthorizedWithEventsAndNowInRange() {
    let range = CalendarTimelineLayout.hourRange(events: [], day: day, calendar: gmt)
    let events = [timed("meet", startHour: 9, endHour: 10)]
    let now = dayStart.addingTimeInterval(10 * 3_600)
    #expect(CalendarTimelineLayout.opensScrolledToNow(status: .authorized, events: events, now: now, range: range))
    #expect(!CalendarTimelineLayout.opensScrolledToNow(status: .notDetermined, events: events, now: now, range: range))
    #expect(!CalendarTimelineLayout.opensScrolledToNow(status: .authorized, events: [], now: now, range: range))
    #expect(!CalendarTimelineLayout.opensScrolledToNow(
        status: .authorized,
        events: events,
        now: dayStart.addingTimeInterval(6 * 3_600),
        range: range
    ))
}

@Test func overlappingTimedEventsUseGreedyColumnsAndLaterEventsReuseColumnZero() {
    let events = [
        timed("a", startHour: 9, endHour: 11),
        timed("b", startHour: 10, endHour: 12),
        timed("c", startHour: 13, endHour: 14),
    ]
    let range = CalendarTimelineLayout.hourRange(events: events, day: day, calendar: gmt)
    let placed = CalendarTimelineLayout.placements(events: events, day: day, range: range)
    #expect(placed.map(\.id) == ["a", "b", "c"])
    #expect(placed.map(\.column) == [0, 1, 0])
    #expect(placed[0].columnCount == 2)
    #expect(placed[1].columnCount == 2)
    #expect(placed[2].columnCount == 1)
}

@Test func connectedOverlapClusterSharesOneColumnCountWithoutHorizontalCollision() {
    let events = [
        timed("a", startHour: 9, endHour: 10),
        timed("b", startHour: 9, endHour: 11),
        timed("c", startHour: 10.5, endHour: 11),
        timed("d", startHour: 10.5, endHour: 11),
    ]
    let range = CalendarTimelineLayout.hourRange(events: events, day: day, calendar: gmt)
    let placed = CalendarTimelineLayout.placements(events: events, day: day, range: range)
    #expect(placed.map(\.id) == ["a", "b", "c", "d"])
    #expect(placed.map(\.column) == [0, 1, 0, 2])
    #expect(placed.allSatisfy { $0.columnCount == 3 })
    for (index, left) in placed.enumerated() {
        for right in placed[(index + 1)...] where left.start < right.end && right.start < left.end {
            let leftEnd = Double(left.column + 1) / Double(left.columnCount)
            let rightStart = Double(right.column) / Double(right.columnCount)
            #expect(leftEnd <= rightStart || Double(right.column + 1) / Double(right.columnCount) <= Double(left.column) / Double(left.columnCount))
        }
    }
}

private actor CountingCalendarEventProvider: CalendarEventProvider {
    var status: CalendarAuthStatus
    var storedEvents: [CalendarEventItem]
    var requestCount = 0

    init(status: CalendarAuthStatus, events: [CalendarEventItem] = []) {
        self.status = status
        self.storedEvents = events
    }

    var authStatus: CalendarAuthStatus { get async { status } }

    func requestAccess() async -> CalendarAuthStatus {
        requestCount += 1
        if status == .notDetermined { status = .authorized }
        return status
    }

    func events(from start: Date, to end: Date) async throws -> [CalendarEventItem] {
        storedEvents.filter { $0.start < end && $0.end > start }
    }
}

@MainActor
@Test func loadDoesNotRequestCalendarAccessAndConnectCalendarRequestsOnce() async throws {
    let period = try #require(PeriodKey(rawValue: "2026-04-15"))
    // SpreadSession.load uses PeriodKey.dateInterval() in TimeZone.current.
    let range = try #require(period.dateInterval())
    let provider = CountingCalendarEventProvider(
        status: .notDetermined,
        events: [CalendarEventItem(id: "meet", title: "Meet", start: range.start.addingTimeInterval(3_600), end: range.start.addingTimeInterval(7_200))]
    )
    let session = SpreadSession(repository: EmptyGoalRepository(), calendar: provider)
    await session.load(period: period)
    #expect(session.authStatus == .notDetermined)
    #expect(session.events.isEmpty)
    #expect(await provider.requestCount == 0)
    await session.connectCalendar(period: period)
    #expect(await provider.requestCount == 1)
    #expect(session.authStatus == .authorized)
    #expect(session.events.map(\.id) == ["meet"])
}

private actor EmptyGoalRepository: GoalRepository {
    func goals(for periodKey: PeriodKey) async throws -> [Goal] { [] }
    func allGoals() async throws -> [Goal] { [] }
    func goal(id: UUID) async throws -> Goal? { nil }
    func descendants(of id: UUID) async throws -> [Goal] { [] }
    func ancestors(of id: UUID) async throws -> [Goal] { [] }
    func save(_ goal: Goal) async throws {}
    func saveAll(_ goals: [Goal]) async throws {}
    func delete(id: UUID) async throws {}
}
