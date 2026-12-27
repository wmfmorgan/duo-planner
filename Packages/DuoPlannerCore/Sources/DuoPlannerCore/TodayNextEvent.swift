import Foundation

public enum TodayNextEvent {
    public static func upcoming(
        events: [CalendarEventItem],
        authStatus: CalendarAuthStatus,
        now: Date,
        day: DateInterval
    ) -> CalendarEventItem? {
        guard authStatus == .authorized else { return nil }
        return events
            .filter { event in
                !event.isAllDay
                    && event.start > now
                    && event.start >= day.start
                    && event.start < day.end
            }
            .min { lhs, rhs in
                if lhs.start != rhs.start { return lhs.start < rhs.start }
                if lhs.title != rhs.title { return lhs.title < rhs.title }
                return lhs.id < rhs.id
            }
    }
}
