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
