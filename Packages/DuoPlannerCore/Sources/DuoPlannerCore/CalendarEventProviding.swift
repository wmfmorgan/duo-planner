import Foundation

public enum CalendarAuthStatus: String, Sendable {
    case notDetermined, authorized, denied, restricted, writeOnly
}

public struct CalendarEventItem: Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var start: Date
    public var end: Date
    public var isAllDay: Bool

    public init(id: String, title: String, start: Date, end: Date, isAllDay: Bool = false) {
        self.id = id
        self.title = title
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
    }
}

public protocol CalendarEventProvider: Sendable {
    var authStatus: CalendarAuthStatus { get async }
    func requestAccess() async -> CalendarAuthStatus
    func events(from start: Date, to end: Date) async throws -> [CalendarEventItem]
}

public final class StubCalendarEventProvider: CalendarEventProvider, @unchecked Sendable {
    public var status: CalendarAuthStatus
    public var storedEvents: [CalendarEventItem]

    public init(status: CalendarAuthStatus = .authorized, events: [CalendarEventItem] = []) {
        self.status = status
        self.storedEvents = events
    }

    public var authStatus: CalendarAuthStatus { get async { status } }

    public func requestAccess() async -> CalendarAuthStatus {
        if status == .notDetermined { status = .authorized }
        return status
    }

    public func events(from start: Date, to end: Date) async throws -> [CalendarEventItem] {
        CalendarEventItem.displaySorted(storedEvents.filter { $0.start < end && $0.end > start })
    }
}
