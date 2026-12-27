import CoreGraphics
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
        do {
            _ = try await store.requestFullAccessToEvents()
        } catch {
            return await authStatus
        }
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
                isAllDay: event.isAllDay,
                calendarName: event.calendar?.title,
                calendarColor: Self.srgb(from: event.calendar?.cgColor)
            )
        }
        return CalendarEventItem.displaySorted(items)
    }

    nonisolated static func srgb(from cgColor: CGColor?) -> CalendarSRGB? {
        guard let cgColor else { return nil }
        let converted = CGColorSpace(name: CGColorSpace.sRGB).flatMap {
            cgColor.converted(to: $0, intent: .defaultIntent, options: nil)
        } ?? cgColor
        guard let components = converted.components, !components.isEmpty else { return nil }
        if converted.numberOfComponents >= 3 {
            return CalendarSRGB(red: Double(components[0]), green: Double(components[1]), blue: Double(components[2]))
        }
        return CalendarSRGB(red: Double(components[0]), green: Double(components[0]), blue: Double(components[0]))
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
