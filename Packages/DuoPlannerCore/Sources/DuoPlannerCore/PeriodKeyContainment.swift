import Foundation

extension PeriodKey {
    /// A period contains itself and every strictly finer period that falls inside it.
    /// ISO weeks belong to a year/quarter/month by the week's Thursday.
    public func contains(_ child: PeriodKey) -> Bool {
        if self == child { return true }
        guard level < child.level else { return false }
        if level == .life { return true }
        if level == .week { return child.level == .day && child.isoWeekRawValue == rawValue }
        if child.level == .week {
            guard let thursday = child.isoWeekThursday else { return false }
            return contains(isoThursday: thursday)
        }
        guard child.calendarYear == calendarYear else { return false }
        switch level {
        case .year: return true
        case .quarter: return child.monthNumber.map(quarterNumber(forMonth:)) == quarterNumber
        case .month: return child.monthNumber == monthNumber
        default: return false
        }
    }

    private func contains(isoThursday date: Date) -> Bool {
        let year = Self.isoCalendar.component(.year, from: date)
        let month = Self.isoCalendar.component(.month, from: date)
        guard year == calendarYear else { return false }
        switch level {
        case .year: return true
        case .quarter: return quarterNumber == quarterNumber(forMonth: month)
        case .month: return monthNumber == month
        default: return false
        }
    }

    private var calendarYear: Int { Int(rawValue.prefix(4)) ?? -1 }

    private var quarterNumber: Int { Int(rawValue.suffix(1)) ?? -1 }

    private var monthNumber: Int? {
        switch level {
        case .month: return Int(rawValue.suffix(2))
        case .day:
            let parts = rawValue.split(separator: "-")
            return parts.count == 3 ? Int(parts[1]) : nil
        default: return nil
        }
    }

    private func quarterNumber(forMonth month: Int) -> Int { (month - 1) / 3 + 1 }

    private var isoWeekRawValue: String? {
        guard let date = dayDate else { return nil }
        let c = Self.isoCalendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        guard let year = c.yearForWeekOfYear, let week = c.weekOfYear else { return nil }
        return String(format: "%04d-W%02d", year, week)
    }

    private var dayDate: Date? {
        guard level == .day else { return nil }
        let parts = rawValue.split(separator: "-")
        guard parts.count == 3, let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]) else { return nil }
        return Self.isoCalendar.date(from: DateComponents(year: y, month: m, day: d))
    }

    private var isoWeekThursday: Date? {
        guard level == .week, let year = Int(rawValue.prefix(4)), let week = Int(rawValue.suffix(2)) else { return nil }
        var components = DateComponents()
        components.yearForWeekOfYear = year
        components.weekOfYear = week
        components.weekday = 5
        guard let date = Self.isoCalendar.date(from: components) else { return nil }
        let check = Self.isoCalendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        guard check.yearForWeekOfYear == year, check.weekOfYear == week else { return nil }
        return date
    }

    private static let isoCalendar: Calendar = {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? TimeZone(identifier: "GMT")!
        return calendar
    }()
}
