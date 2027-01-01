import Foundation

public enum GoalEditing: Sendable {
    private static let validYears = 1000...9999

    public static func currentPeriod(for level: TimeframeLevel, containing day: PeriodKey) -> PeriodKey {
        if level == .life { return .life }
        return level == .day ? day : day.ancestorPeriodKeys().first { $0.level == level } ?? day
    }

    public static func rootDefaults(selectedPill: TimeframeLevel?, today: PeriodKey) -> (level: TimeframeLevel, period: PeriodKey) {
        let level = selectedPill ?? .day
        return (level, currentPeriod(for: level, containing: today))
    }

    public static func childLevel(under parentLevel: TimeframeLevel) -> TimeframeLevel {
        TimeframeLevel.allCases.drop { $0 != parentLevel }.dropFirst().first ?? .day
    }

    public static func childDefaults(under parent: Goal, today: PeriodKey) -> (level: TimeframeLevel, period: PeriodKey) {
        let level = childLevel(under: parent.level)
        if parent.level == .day { return (.day, parent.periodKey) }
        let todayPeriod = currentPeriod(for: level, containing: today)
        if parent.periodKey.contains(todayPeriod) { return (level, todayPeriod) }
        return (level, firstPeriod(of: level, inside: parent.periodKey) ?? todayPeriod)
    }

    public static func firstPeriod(of level: TimeframeLevel, inside parent: PeriodKey) -> PeriodKey? {
        boundaryPeriod(of: level, inside: parent, first: true)
    }

    public static func lastPeriod(of level: TimeframeLevel, inside parent: PeriodKey) -> PeriodKey? {
        boundaryPeriod(of: level, inside: parent, first: false)
    }

    public static func stepPeriod(_ period: PeriodKey, delta: Int, within parent: PeriodKey?) -> PeriodKey? {
        guard delta != 0 else { return period }
        let parts = period.rawValue.split(separator: "-")
        let next: PeriodKey? = switch period.level {
        case .life, .day: nil
        case .year: Int(period.rawValue).flatMap { validYears.contains($0 + delta) ? PeriodKey(rawValue: String(format: "%04d", $0 + delta)) : nil }
        case .quarter: stepUnit(parts: parts, dropPrefix: 1, base: 4, delta: delta, format: "%04d-Q%d")
        case .month: stepUnit(parts: parts, dropPrefix: 0, base: 12, delta: delta, format: "%04d-%02d")
        case .week:
            period.isoWeekThursday.flatMap { PeriodKey.isoCalendar.date(byAdding: .day, value: delta * 7, to: $0) }.flatMap { moved in
                let components = PeriodKey.isoCalendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: moved)
                guard let year = components.yearForWeekOfYear, let week = components.weekOfYear, validYears.contains(year) else { return nil }
                return PeriodKey(rawValue: String(format: "%04d-W%02d", year, week))
            }
        }
        guard let candidate = next, parent?.contains(candidate) ?? true else { return nil }
        return candidate
    }

    private static func boundaryPeriod(of level: TimeframeLevel, inside parent: PeriodKey, first: Bool) -> PeriodKey? {
        guard parent.level != .life, parent.level <= level else { return nil }
        if parent.level == level { return parent }
        let pick: ([PeriodKey]) -> PeriodKey? = { first ? $0.first : $0.last }
        switch level {
        case .life, .year: return nil
        case .quarter: return pick(parent.childPeriods())
        case .month: return boundaryPeriod(of: .quarter, inside: parent, first: first).flatMap { pick($0.childPeriods()) }
        case .week: return boundaryPeriod(of: .month, inside: parent, first: first).flatMap { pick($0.childPeriods()) }
        case .day:
            if parent.level == .week { return pick(parent.containedDays()) }
            guard let edgeMonth = boundaryPeriod(of: .month, inside: parent, first: first) else { return nil }
            if first { return PeriodKey(rawValue: "\(edgeMonth.rawValue)-01") }
            guard let lastWeek = edgeMonth.childPeriods().last else { return nil }
            let nextWeekDays = stepPeriod(lastWeek, delta: 1, within: nil)?.containedDays() ?? []
            return (lastWeek.containedDays() + nextWeekDays).last { edgeMonth.contains($0) }
        }
    }

    private static func stepUnit(parts: [Substring], dropPrefix: Int, base: Int, delta: Int, format: String) -> PeriodKey? {
        guard parts.count == 2, let year = Int(parts[0]), let unit = Int(parts[1].dropFirst(dropPrefix)) else { return nil }
        let total = year * base + (unit - 1) + delta
        let remainder = ((total % base) + base) % base
        let nextYear = (total - remainder) / base
        return validYears.contains(nextYear) ? PeriodKey(rawValue: String(format: format, nextYear, remainder + 1)) : nil
    }
}
