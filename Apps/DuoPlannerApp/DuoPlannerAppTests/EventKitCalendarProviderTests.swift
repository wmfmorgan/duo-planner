import EventKit
import Testing
import DuoPlannerCore
@testable import DuoPlannerApp

@Test func eventKitAuthorizationStatusMapsToCalendarAuthStatus() {
    #expect(EventKitCalendarProvider.map(.notDetermined) == .notDetermined)
    #expect(EventKitCalendarProvider.map(.restricted) == .restricted)
    #expect(EventKitCalendarProvider.map(.denied) == .denied)
    #expect(EventKitCalendarProvider.map(.fullAccess) == .authorized)
    #expect(EventKitCalendarProvider.map(.writeOnly) == .writeOnly)
    #expect(EventKitCalendarProvider.map(.authorized) == .authorized)
}

@Test func srgbFromNilCGColorIsNil() {
    #expect(EventKitCalendarProvider.srgb(from: nil) == nil)
}

@Test func occurrenceIDDistinguishesRecurringEventsWithSameIdentifier() {
    let first = Date(timeIntervalSince1970: 1_776_211_200)
    let second = first.addingTimeInterval(86_400)
    let a = EventKitCalendarProvider.occurrenceID(eventIdentifier: "series-1", title: "Standup", startDate: first)
    let b = EventKitCalendarProvider.occurrenceID(eventIdentifier: "series-1", title: "Standup", startDate: second)
    #expect(a != b)
    #expect(a == "series-1-1776211200")
    #expect(b == "series-1-1776297600")
}
