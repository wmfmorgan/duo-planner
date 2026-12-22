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
    /// Day ancestors use the day's calendar month/quarter/year plus its ISO week.
    nonisolated public func ancestorPeriodKeys() -> [PeriodKey] {
        if level == .day {
            var keys: [PeriodKey] = []
            if let weekRaw = isoWeekRawValue, let week = PeriodKey(rawValue: weekRaw) { keys.append(week) }
            let parts = rawValue.split(separator: "-")
            guard parts.count == 3, let month = Int(parts[1]),
                  let monthKey = PeriodKey(rawValue: "\(parts[0])-\(parts[1])"),
                  let quarterKey = PeriodKey(rawValue: "\(parts[0])-Q\((month - 1) / 3 + 1)"),
                  let yearKey = PeriodKey(rawValue: String(parts[0]))
            else { return keys }
            return keys + [monthKey, quarterKey, yearKey, .life]
        }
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
            guard let thursday = isoWeekThursday else { return nil }
            let parts = Self.isoCalendar.dateComponents([.year, .month], from: thursday)
            guard let year = parts.year, let month = parts.month else { return nil }
            return PeriodKey(rawValue: String(format: "%04d-%02d", year, month))
        case .day:
            return isoWeekRawValue.flatMap(PeriodKey.init(rawValue:))
        }
    }

    nonisolated static func activeYears(in goals: [Goal]) -> [PeriodKey] {
        Set(goals.compactMap { goal -> String? in
            guard goal.periodKey.level != .life, goal.status != .cancelled else { return nil }
            return String(goal.periodKey.rawValue.prefix(4))
        }).sorted().compactMap { PeriodKey(rawValue: $0) }
    }

    nonisolated private static func isoWeeks(containedIn month: PeriodKey) -> [PeriodKey] {
        let year = Int(month.rawValue.prefix(4)) ?? 0
        return (1...53).compactMap { week -> PeriodKey? in
            guard let key = PeriodKey(rawValue: String(format: "%04d-W%02d", year, week)),
                  month.contains(key) else { return nil }
            return key
        }
    }
}
