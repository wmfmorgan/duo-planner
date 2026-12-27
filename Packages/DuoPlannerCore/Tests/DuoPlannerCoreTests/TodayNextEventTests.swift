import Foundation
import Testing
@testable import DuoPlannerCore

private let dayStart = Date(timeIntervalSince1970: 1_776_211_200) // 2026-04-15 00:00:00 GMT
private let day = DateInterval(start: dayStart, duration: 86_400)
private let now = dayStart.addingTimeInterval(10 * 3_600)

private func event(
    _ id: String,
    title: String? = nil,
    startHour: Double,
    durationHours: Double = 1,
    allDay: Bool = false
) -> CalendarEventItem {
    CalendarEventItem(
        id: id,
        title: title ?? id,
        start: dayStart.addingTimeInterval(startHour * 3_600),
        end: dayStart.addingTimeInterval((startHour + durationHours) * 3_600),
        isAllDay: allDay
    )
}

@Test func nextEventRequiresFullCalendarAccess() {
    let upcoming = event("standup", startHour: 14)
    for status in [CalendarAuthStatus.notDetermined, .denied, .restricted, .writeOnly] {
        #expect(TodayNextEvent.upcoming(events: [upcoming], authStatus: status, now: now, day: day) == nil)
    }
    #expect(TodayNextEvent.upcoming(events: [upcoming], authStatus: .authorized, now: now, day: day)?.id == "standup")
}

@Test func nextEventIgnoresAllDayStartedPastAndEmptyLists() {
    let allDay = event("offsite", startHour: 0, durationHours: 24, allDay: true)
    let started = event("live", startHour: 9, durationHours: 2)
    let atNow = event("now", startHour: 10)
    let past = event("early", startHour: 8)
    #expect(TodayNextEvent.upcoming(events: [allDay], authStatus: .authorized, now: now, day: day) == nil)
    #expect(TodayNextEvent.upcoming(events: [started, atNow, past], authStatus: .authorized, now: now, day: day) == nil)
    #expect(TodayNextEvent.upcoming(events: [], authStatus: .authorized, now: now, day: day) == nil)
}

@Test func nextEventReturnsEarliestUpcomingTimedEventToday() {
    let later = event("review", startHour: 16)
    let earlier = event("standup", startHour: 14)
    let tomorrow = CalendarEventItem(
        id: "tomorrow",
        title: "tomorrow",
        start: day.end.addingTimeInterval(3_600),
        end: day.end.addingTimeInterval(7_200)
    )
    let chosen = TodayNextEvent.upcoming(
        events: [later, earlier, tomorrow, event("offsite", startHour: 0, durationHours: 24, allDay: true)],
        authStatus: .authorized,
        now: now,
        day: day
    )
    #expect(chosen?.id == "standup")
}

@Test func nextEventBreaksSameStartTiesByTitleThenID() {
    let beta = event("b", title: "Beta", startHour: 14)
    let alphaLateID = event("z", title: "Alpha", startHour: 14)
    let alphaEarlyID = event("a", title: "Alpha", startHour: 14)
    let chosen = TodayNextEvent.upcoming(
        events: [beta, alphaLateID, alphaEarlyID],
        authStatus: .authorized,
        now: now,
        day: day
    )
    #expect(chosen?.id == "a")
}
