import Foundation

public struct ReminderDay: Hashable, Sendable, Comparable {
    public var year: Int
    public var month: Int
    public var day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public init?(period: PeriodKey) {
        guard let parts = period.dayComponents else { return nil }
        self.init(year: parts.year, month: parts.month, day: parts.day)
    }

    public static func < (lhs: ReminderDay, rhs: ReminderDay) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
}

public enum ReminderDue: Hashable, Sendable {
    case allDay(ReminderDay)
    case timed(Date)
}

public struct ReminderItem: Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var listID: String
    public var due: ReminderDue
    public var isCompleted: Bool
    public var completionDate: Date?

    public init(
        id: String,
        title: String,
        listID: String,
        due: ReminderDue,
        isCompleted: Bool = false,
        completionDate: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.listID = listID
        self.due = due
        self.isCompleted = isCompleted
        self.completionDate = completionDate
    }
}

public struct ReminderList: Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var color: CalendarSRGB?

    public init(id: String, title: String, color: CalendarSRGB? = nil) {
        self.id = id
        self.title = title
        self.color = color
    }
}

public struct ReminderDayGroups: Equatable, Sendable {
    public var overdue: [ReminderItem]
    public var dueToday: [ReminderItem]

    public init(overdue: [ReminderItem] = [], dueToday: [ReminderItem] = []) {
        self.overdue = overdue
        self.dueToday = dueToday
    }
}

public enum ReminderAuthStatus: String, Sendable {
    case notDetermined, denied, fullAccess
}

public enum ReminderConnectionState: String, Sendable {
    case notConnected, denied, needsListChoice, ready, failed
}
