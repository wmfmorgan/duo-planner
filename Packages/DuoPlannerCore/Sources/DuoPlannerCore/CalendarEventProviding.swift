import Foundation

public enum CalendarAuthStatus: String, Sendable {
    case notDetermined, authorized, denied, restricted, writeOnly
}

public struct CalendarSRGB: Hashable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double
    public init(red: Double, green: Double, blue: Double) {
        self.red = red; self.green = green; self.blue = blue
    }
}

public struct CalendarEventItem: Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var start: Date
    public var end: Date
    public var isAllDay: Bool
    public var calendarName: String?
    public var calendarColor: CalendarSRGB?

    public init(id: String, title: String, start: Date, end: Date, isAllDay: Bool = false, calendarName: String? = nil, calendarColor: CalendarSRGB? = nil) {
        self.id = id
        self.title = title
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
        self.calendarName = calendarName
        self.calendarColor = calendarColor
    }
}

public protocol CalendarEventProvider: Sendable {
    var authStatus: CalendarAuthStatus { get async }
    func requestAccess() async -> CalendarAuthStatus
    func events(from start: Date, to end: Date) async throws -> [CalendarEventItem]
}

public actor StubCalendarEventProvider: CalendarEventProvider {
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
