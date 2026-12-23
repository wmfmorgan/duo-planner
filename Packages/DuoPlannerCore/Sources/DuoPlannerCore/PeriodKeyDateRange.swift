import Foundation

extension PeriodKey {
    /// Gregorian Day key for the calendar day that contains `date` in `timeZone`.
    public static func day(containing date: Date, timeZone: TimeZone) -> PeriodKey {
        guard let key = dayKey(containing: date, timeZone: timeZone) else {
            preconditionFailure("invalid day PeriodKey for date in \(timeZone.identifier)")
        }
        return key
    }

    /// Local-calendar interval covering this Day or ISO Week. Other levels return nil.
    public func dateInterval(calendar: Calendar = .gregorianLocal) -> DateInterval? {
        switch level {
        case .day:
            guard let start = startOfDay(in: calendar),
                  let end = calendar.date(byAdding: .day, value: 1, to: start)
            else { return nil }
            return DateInterval(start: start, end: end)
        case .week:
            let days = containedDays(calendar: calendar)
            guard let first = days.first?.dateInterval(calendar: calendar),
                  let last = days.last?.dateInterval(calendar: calendar)
            else { return nil }
            return DateInterval(start: first.start, end: last.end)
        default:
            return nil
        }
    }

    /// Monday–Sunday `PeriodKey`s for an ISO week; empty for other levels.
    public func containedDays(calendar: Calendar = .gregorianLocal) -> [PeriodKey] {
        guard level == .week, let monday = isoMonday(in: calendar) else { return [] }
        return (0..<7).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: monday) else { return nil }
            return PeriodKey.dayKey(containing: date, timeZone: calendar.timeZone)
        }
    }

    private static func dayKey(containing date: Date, timeZone: TimeZone) -> PeriodKey? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        guard let year = parts.year, let month = parts.month, let day = parts.day else { return nil }
        let raw = String(format: "%04d-%02d-%02d", year, month, day)
        return PeriodKey(rawValue: raw)
    }

    private func startOfDay(in calendar: Calendar) -> Date? {
        let parts = rawValue.split(separator: "-")
        guard level == .day, parts.count == 3,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2])
        else { return nil }
        return calendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    private func isoMonday(in calendar: Calendar) -> Date? {
        guard level == .week, let year = Int(rawValue.prefix(4)), let week = Int(rawValue.suffix(2)) else { return nil }
        var iso = Calendar(identifier: .iso8601)
        iso.timeZone = calendar.timeZone
        var components = DateComponents()
        components.yearForWeekOfYear = year
        components.weekOfYear = week
        components.weekday = 2
        guard let date = iso.date(from: components) else { return nil }
        let check = iso.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        guard check.yearForWeekOfYear == year, check.weekOfYear == week else { return nil }
        return calendar.startOfDay(for: date)
    }
}

extension Calendar {
    public static var gregorianLocal: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }
}
