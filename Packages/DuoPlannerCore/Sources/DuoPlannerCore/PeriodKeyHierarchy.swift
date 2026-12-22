import Foundation

public struct PeriodRollup: Hashable, Sendable, Identifiable {
    public var id: String { period.rawValue }
    public var period: PeriodKey
    public var goalCount: Int
    public var progress: Double

    public init(period: PeriodKey, goalCount: Int, progress: Double) {
        self.period = period
        self.goalCount = goalCount
        self.progress = progress
    }
}

extension PeriodKey {
    /// Immediate child periods: Year→4 Quarters, Quarter→3 Months, Month→ISO weeks, Week→days.
    /// Life children are active years found in `goals`.
    nonisolated public func childPeriods(in goals: [Goal] = []) -> [PeriodKey] {
        switch level {
        case .life:
            return Self.activeYears(in: goals)
        case .year:
            return (1...4).compactMap { PeriodKey(rawValue: "\(rawValue)-Q\($0)") }
        case .quarter:
            let start = ((Int(rawValue.suffix(1)) ?? 1) - 1) * 3 + 1
            let year = String(rawValue.prefix(4))
            return (start..<(start + 3)).compactMap { PeriodKey(rawValue: String(format: "%@-%02d", year, $0)) }
        case .month:
            return Self.isoWeeks(containedIn: self)
        case .week:
            return containedDays()
        case .day:
            return []
        }
    }

    /// Coarser period keys from the immediate parent up through Life.
    nonisolated public func ancestorPeriodKeys() -> [PeriodKey] {
        var keys: [PeriodKey] = []
        var cursor = parentPeriod
        while let key = cursor {
            keys.append(key)
            cursor = key.parentPeriod
        }
        return keys
    }

    nonisolated public var parentPeriod: PeriodKey? {
        switch level {
        case .life:
            return nil
        case .year:
            return .life
        case .quarter, .month:
            return PeriodKey(rawValue: String(rawValue.prefix(4))).flatMap { year in
                level == .quarter ? year : PeriodKey(rawValue: String(format: "%@-Q%d", year.rawValue, ((Int(rawValue.suffix(2)) ?? 1) - 1) / 3 + 1))
            }
        case .week:
            guard let thursday = isoThursday else { return nil }
            let parts = Self.isoCalendar.dateComponents([.year, .month], from: thursday)
            guard let year = parts.year, let month = parts.month else { return nil }
            return PeriodKey(rawValue: String(format: "%04d-%02d", year, month))
        case .day:
            return isoWeekKey
        }
    }

    nonisolated static func activeYears(in goals: [Goal]) -> [PeriodKey] {
        Set(goals.compactMap { goal -> String? in
            guard goal.periodKey.level != .life, goal.status != .archived else { return nil }
            return String(goal.periodKey.rawValue.prefix(4))
        }).sorted().compactMap { PeriodKey(rawValue: $0) }
    }

    nonisolated private static func isoWeeks(containedIn month: PeriodKey) -> [PeriodKey] {
        let year = Int(month.rawValue.prefix(4)) ?? 0
        return ((year - 1)...(year + 1)).flatMap { weekYear in
            (1...53).compactMap { week -> PeriodKey? in
                guard let key = PeriodKey(rawValue: String(format: "%04d-W%02d", weekYear, week)),
                      month.contains(key) else { return nil }
                return key
            }
        }
    }

    nonisolated private var isoThursday: Date? {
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

    nonisolated private var isoWeekKey: PeriodKey? {
        let parts = rawValue.split(separator: "-")
        guard level == .day, parts.count == 3,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              let date = Self.isoCalendar.date(from: DateComponents(year: year, month: month, day: day))
        else { return nil }
        let c = Self.isoCalendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        guard let weekYear = c.yearForWeekOfYear, let week = c.weekOfYear else { return nil }
        return PeriodKey(rawValue: String(format: "%04d-W%02d", weekYear, week))
    }

    nonisolated private static let isoCalendar: Calendar = {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = TimeZone.gmt
        return calendar
    }()
}
