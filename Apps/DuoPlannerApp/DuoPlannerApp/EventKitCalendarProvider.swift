import DuoPlannerCore
import EventKit
import Foundation

@MainActor
final class EventKitCalendarProvider: CalendarEventProvider {
    private let store: EKEventStore

    init(store: EKEventStore = EKEventStore()) {
        self.store = store
    }

    var authStatus: CalendarAuthStatus {
        get async { Self.map(EKEventStore.authorizationStatus(for: .event)) }
    }

    func requestAccess() async -> CalendarAuthStatus {
        _ = try? await store.requestFullAccessToEvents()
        return await authStatus
    }

    func events(from start: Date, to end: Date) async throws -> [CalendarEventItem] {
        guard await authStatus.allowsEventRead else { return [] }
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        let items = store.events(matching: predicate).map { event in
            CalendarEventItem(
                id: Self.occurrenceID(
                    eventIdentifier: event.eventIdentifier,
                    title: event.title,
                    startDate: event.startDate
                ),
                title: event.title ?? "",
                start: event.startDate,
                end: event.endDate,
                isAllDay: event.isAllDay
            )
        }
        return CalendarEventItem.displaySorted(items)
    }

    nonisolated static func occurrenceID(eventIdentifier: String?, title: String?, startDate: Date) -> String {
        "\(eventIdentifier ?? title ?? "")-\(Int(startDate.timeIntervalSince1970))"
    }

    nonisolated static func map(_ status: EKAuthorizationStatus) -> CalendarAuthStatus {
        switch status {
        case .notDetermined: return .notDetermined
        case .restricted: return .restricted
        case .denied: return .denied
        case .fullAccess: return .authorized
        case .writeOnly: return .writeOnly
        case .authorized: return .authorized
        @unknown default: return .denied
        }
    }
}
