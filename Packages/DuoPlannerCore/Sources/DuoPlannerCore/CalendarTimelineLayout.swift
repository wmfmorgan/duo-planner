import Foundation

public enum CalendarTimelineLayout {
    public static let hourHeight = 56.0
    public static let defaultStartHour = 7
    public static let defaultEndHour = 20

    public struct HourRange: Equatable, Sendable {
        public var start: Date
        public var end: Date
        public var startHour: Int
        public var endHour: Int
        public var hourCount: Int { endHour - startHour }
    }

    public struct TimedPlacement: Equatable, Sendable {
        public var id: String
        public var start: Date
        public var end: Date
        public var column: Int
        public var columnCount: Int
        public var y: Double
        public var height: Double
    }

    public static func clip(_ event: CalendarEventItem, to day: DateInterval) -> CalendarEventItem? {
        guard event.start < day.end, event.end > day.start else { return nil }
        if event.isAllDay { return event }
        var clipped = event
        clipped.start = max(event.start, day.start)
        clipped.end = min(event.end, day.end)
        return clipped.start < clipped.end ? clipped : nil
    }

    public static func hourRange(events: [CalendarEventItem], day: DateInterval, calendar: Calendar = .gregorianLocal) -> HourRange {
        var startHour = defaultStartHour
        var endHour = defaultEndHour
        for event in events {
            guard let clipped = clip(event, to: day), !clipped.isAllDay else { continue }
            startHour = min(startHour, hourIndex(clipped.start, dayStart: day.start, calendar: calendar, roundingUp: false))
            endHour = max(endHour, hourIndex(clipped.end, dayStart: day.start, calendar: calendar, roundingUp: true))
        }
        let start = calendar.date(byAdding: .hour, value: startHour, to: day.start) ?? day.start
        let end = calendar.date(byAdding: .hour, value: endHour, to: day.start) ?? day.end
        return HourRange(start: start, end: end, startHour: startHour, endHour: endHour)
    }

    public static func placements(events: [CalendarEventItem], day: DateInterval, range: HourRange, hourHeight: Double = hourHeight) -> [TimedPlacement] {
        let timed = events.compactMap { clip($0, to: day) }.filter { !$0.isAllDay }.sorted {
            if $0.start != $1.start { return $0.start < $1.start }
            if $0.end != $1.end { return $0.end < $1.end }
            return $0.id < $1.id
        }
        var columnEnds: [Date] = []
        var assigned: [(CalendarEventItem, Int)] = []
        for event in timed {
            var column = 0
            while column < columnEnds.count, columnEnds[column] > event.start { column += 1 }
            if column == columnEnds.count { columnEnds.append(event.end) } else { columnEnds[column] = event.end }
            assigned.append((event, column))
        }
        var placed: [TimedPlacement] = []
        var index = 0
        while index < assigned.count {
            var clusterEnd = assigned[index].0.end
            var next = index + 1
            while next < assigned.count, assigned[next].0.start < clusterEnd {
                clusterEnd = max(clusterEnd, assigned[next].0.end)
                next += 1
            }
            let columnCount = (assigned[index..<next].map(\.1).max() ?? 0) + 1
            for (event, column) in assigned[index..<next] {
                placed.append(TimedPlacement(
                    id: event.id, start: event.start, end: event.end, column: column, columnCount: columnCount,
                    y: event.start.timeIntervalSince(range.start) / 3_600 * hourHeight,
                    height: max(event.end.timeIntervalSince(event.start) / 3_600 * hourHeight, 1)
                ))
            }
            index = next
        }
        return placed
    }

    public static func nowOffset(now: Date, range: HourRange, hourHeight: Double = hourHeight) -> Double? {
        guard now >= range.start, now < range.end else { return nil }
        return now.timeIntervalSince(range.start) / 3_600 * hourHeight
    }

    public static func opensScrolledToNow(status: CalendarAuthStatus, events: [CalendarEventItem], now: Date, range: HourRange) -> Bool {
        status == .authorized && !events.isEmpty && nowOffset(now: now, range: range) != nil
    }

    private static func hourIndex(_ date: Date, dayStart: Date, calendar: Calendar, roundingUp: Bool) -> Int {
        if date >= (calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart) { return 24 }
        let hour = calendar.component(.hour, from: date)
        guard roundingUp else { return hour }
        let partial = calendar.component(.minute, from: date) > 0 || calendar.component(.second, from: date) > 0
        return partial ? hour + 1 : hour
    }
}
