import Foundation

public enum GoalEditing: Sendable {
    public static let maxTreeDepth = 6

    public static func currentPeriod(for level: TimeframeLevel, containing day: PeriodKey) -> PeriodKey {
        if level == .life { return .life }
        if level == .day { return day }
        return day.ancestorPeriodKeys().first { $0.level == level } ?? day
    }
    public static func rootDefaults(selectedPill: TimeframeLevel?, today: PeriodKey) -> (level: TimeframeLevel, period: PeriodKey) {
        let level = selectedPill ?? .day
        return (level, currentPeriod(for: level, containing: today))
    }
    public static func childLevel(under parentLevel: TimeframeLevel) -> TimeframeLevel {
        switch parentLevel {
        case .life: .year; case .year: .quarter; case .quarter: .month; case .month: .week; case .week, .day: .day
        }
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
        case .year:
            Int(period.rawValue).flatMap { y in (1000...9999).contains(y + delta) ? PeriodKey(rawValue: String(format: "%04d", y + delta)) : nil }
        case .quarter: stepUnit(parts: parts, dropPrefix: 1, base: 4, delta: delta, format: "%04d-Q%d")
        case .month: stepUnit(parts: parts, dropPrefix: 0, base: 12, delta: delta, format: "%04d-%02d")
        case .week:
            period.isoWeekThursday
                .flatMap { PeriodKey.isoCalendar.date(byAdding: .day, value: delta * 7, to: $0) }
                .flatMap { moved in
                    let c = PeriodKey.isoCalendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: moved)
                    guard let y = c.yearForWeekOfYear, let w = c.weekOfYear, (1000...9999).contains(y) else { return nil }
                    return PeriodKey(rawValue: String(format: "%04d-W%02d", y, w))
                }
        }
        guard let candidate = next, parent?.contains(candidate) ?? true else { return nil }
        return candidate
    }
    public static func clampPeriod(_ period: PeriodKey, into parent: PeriodKey) -> PeriodKey {
        if parent == .life || parent.contains(period) { return period }
        if parent.level == .day && period.level == .day { return parent }
        guard let first = firstPeriod(of: period.level, inside: parent), let last = lastPeriod(of: period.level, inside: parent) else { return period }
        return period.rawValue < first.rawValue ? first : last
    }
    public static func dateSpan(for period: PeriodKey, locale: Locale = .current, timeZone: TimeZone = .current) -> String? {
        guard period.level != .life, period.level != .day, let b = dayBounds(of: period, timeZone: timeZone) else { return nil }
        var s = b.sameYear ? Date.FormatStyle().month(.abbreviated).day() : Date.FormatStyle().month(.abbreviated).day().year()
        var e = Date.FormatStyle().month(.abbreviated).day().year()
        s.locale = locale; s.timeZone = timeZone; e.locale = locale; e.timeZone = timeZone
        return "\(b.start.formatted(s)) – \(b.end.formatted(e))"
    }
    public static func dayRange(within parent: PeriodKey?, calendar: Calendar = .gregorianLocal) -> ClosedRange<Date>? {
        guard let parent, parent.level != .life, let b = dayBounds(of: parent, timeZone: calendar.timeZone) else { return nil }
        return b.start...b.end
    }
    public static func isLevelAllowed(_ level: TimeframeLevel, parent: Goal?) -> Bool {
        guard let parent else { return true }
        return parent.level == .day ? level == .day : parent.level < level
    }
    public static func levelRestrictionNote(for parent: Goal?) -> String? {
        guard let parent else { return nil }
        let p = GoalTreeOutline.levelName(parent.level), next = childLevel(under: parent.level)
        return next == .day ? "Its parent is a \(p) goal, so it must be a Day goal." : "Its parent is a \(p) goal, so it must be \(GoalTreeOutline.levelName(next)) or lower."
    }
    public static func retargetPeriod(from oldPeriod: PeriodKey, to newLevel: TimeframeLevel, parent: Goal?, today: PeriodKey) -> PeriodKey {
        if newLevel == .life { return .life }
        if let parent, parent.level == .day && newLevel == .day { return parent.periodKey }
        let candidate = currentPeriod(for: newLevel, containing: firstPeriod(of: .day, inside: oldPeriod) ?? today)
        return parent.map { clampPeriod(candidate, into: $0.periodKey) } ?? candidate
    }
    public static func incompatibleChildren(of goal: Goal, newLevel: TimeframeLevel, newPeriod: PeriodKey, in goals: [Goal]) -> [Goal] {
        GoalCascade.children(of: goal.id, in: goals).filter { child in
            guard (newLevel == .day && child.level == .day) || newLevel < child.level else { return true }
            if goal.level == .day && newLevel == .day && child.level == .day && child.periodKey == goal.periodKey { return false }
            if newLevel == .day && child.level == .day { return child.periodKey != newPeriod && child.rolledOverFromPeriodKey != newPeriod }
            return !(newPeriod.contains(child.periodKey) || (child.level == .day && child.rolledOverFromPeriodKey.map(newPeriod.contains) == true))
        }
    }
    public static func incompatibleChildrenNote(level: TimeframeLevel, count: Int) -> String? {
        guard count > 0 else { return nil }
        return "Can't change to \(GoalTreeOutline.levelName(level)): \(count == 1 ? "1 sub-goal" : "\(count) sub-goals") wouldn't fit."
    }
    public static func validParents(for goal: Goal, level: TimeframeLevel, period: PeriodKey, in goals: [Goal]) -> [Goal] {
        let descendants = Set(GoalCascade.descendants(of: goal.id, in: goals).map(\.id))
        let height = subtreeHeight(of: goal.id, in: goals, visiting: [goal.id])
        return goals.filter { c in
            guard c.id != goal.id, !descendants.contains(c.id), c.status != .cancelled || c.id == goal.parentID,
                  (c.level == .day && level == .day) || c.level < level else { return false }
            let fits = c.level == .day && level == .day
                ? (c.periodKey == period || (c.id == goal.parentID && goal.rolledOverFromPeriodKey == c.periodKey))
                : (c.periodKey.contains(period) || (level == .day && goal.rolledOverFromPeriodKey.map(c.periodKey.contains) == true))
            return fits && GoalCascade.ancestors(of: c.id, in: goals).count + 1 + height <= maxTreeDepth
        }.sorted { lhs, rhs in lhs.level != rhs.level ? lhs.level < rhs.level : GoalCascade.ordered(lhs, rhs) }
    }
    public static func reparentPeriod(_ period: PeriodKey, into parent: Goal?) -> (period: PeriodKey, moved: Bool) {
        guard let parent else { return (period, false) }
        if parent.level == .day && period.level == .day { return (parent.periodKey, parent.periodKey != period) }
        if parent.periodKey.contains(period) { return (period, false) }
        let clamped = clampPeriod(period, into: parent.periodKey)
        return (clamped, clamped != period)
    }
    public static func sameDaySubGoals(of goal: Goal, in goals: [Goal]) -> [Goal] {
        goal.level == .day ? collectSameDay(of: goal.id, day: goal.periodKey, in: goals, visiting: [goal.id]) : []
    }
    public static func sameDayMoveNote(count: Int) -> String? {
        guard count > 0 else { return nil }
        return count == 1 ? "1 sub-goal on this day will move with it." : "\(count) sub-goals on this day will move with it."
    }
    public static func editedGoals(
        original: Goal, title: String, level: TimeframeLevel, period: PeriodKey, parentID: UUID?, in goals: [Goal], now: Date = Date()
    ) -> [Goal] {
        var updated = original
        updated.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.level = level; updated.periodKey = period; updated.parentID = parentID; updated.updatedAt = now
        if parentID != nil { updated.domain = nil }
        guard original.level == .day && level == .day && period != original.periodKey else { return [updated] }
        return [updated] + sameDaySubGoals(of: original, in: goals).map { child in
            var moved = child; moved.periodKey = period; moved.updatedAt = now; return moved
        }
    }

    private static func boundaryPeriod(of level: TimeframeLevel, inside parent: PeriodKey, first: Bool) -> PeriodKey? {
        if parent.level == .life { return nil }
        if parent.level == level { return parent }
        guard parent.level < level else { return nil }
        switch level {
        case .life, .year: return nil
        case .quarter: return PeriodKey(rawValue: "\(parent.rawValue)-Q\(first ? 1 : 4)")
        case .month:
            if parent.level == .year { return PeriodKey(rawValue: "\(parent.rawValue)-\(first ? "01" : "12")") }
            let months = parent.childPeriods()
            return first ? months.first : months.last
        case .week:
            let weeks = boundaryPeriod(of: .month, inside: parent, first: first)?.childPeriods() ?? []
            return first ? weeks.first : weeks.last
        case .day:
            if parent.level == .week { let days = parent.containedDays(); return first ? days.first : days.last }
            if parent.level == .year { return PeriodKey(rawValue: "\(parent.rawValue)-\(first ? "01-01" : "12-31")") }
            guard let edge = boundaryPeriod(of: .month, inside: parent, first: first) else { return nil }
            let p = edge.rawValue.split(separator: "-")
            guard p.count == 2, let y = Int(p[0]), let m = Int(p[1]) else { return nil }
            let leap = y % 4 == 0 && (y % 100 != 0 || y % 400 == 0)
            let d = first ? 1 : [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][m - 1]
            return PeriodKey(rawValue: String(format: "%04d-%02d-%02d", y, m, d))
        }
    }
    private static func stepUnit(parts: [Substring], dropPrefix: Int, base: Int, delta: Int, format: String) -> PeriodKey? {
        guard parts.count == 2, let y = Int(parts[0]), let u = Int(parts[1].dropFirst(dropPrefix)) else { return nil }
        let total = y * base + (u - 1) + delta
        let rem = ((total % base) + base) % base
        let ny = (total - rem) / base
        return (1000...9999).contains(ny) ? PeriodKey(rawValue: String(format: format, ny, rem + 1)) : nil
    }
    private static func dayBounds(of period: PeriodKey, timeZone: TimeZone) -> (start: Date, end: Date, sameYear: Bool)? {
        guard let first = firstPeriod(of: .day, inside: period), let last = lastPeriod(of: .day, inside: period),
              let fp = first.dayComponents, let lp = last.dayComponents else { return nil }
        var cal = Calendar(identifier: .gregorian); cal.timeZone = timeZone
        guard let start = cal.date(from: DateComponents(year: fp.year, month: fp.month, day: fp.day)),
              let end = cal.date(from: DateComponents(year: lp.year, month: lp.month, day: lp.day)) else { return nil }
        return (start, end, fp.year == lp.year)
    }
    private static func subtreeHeight(of id: UUID, in goals: [Goal], visiting: Set<UUID>) -> Int {
        GoalCascade.children(of: id, in: goals).reduce(0) { deepest, child in
            guard !visiting.contains(child.id) else { return deepest }
            var next = visiting; next.insert(child.id)
            return max(deepest, 1 + subtreeHeight(of: child.id, in: goals, visiting: next))
        }
    }
    private static func collectSameDay(of id: UUID, day: PeriodKey, in goals: [Goal], visiting: Set<UUID>) -> [Goal] {
        GoalCascade.children(of: id, in: goals).flatMap { child -> [Goal] in
            guard child.level == .day, child.periodKey == day, !visiting.contains(child.id) else { return [] }
            var next = visiting; next.insert(child.id)
            return [child] + collectSameDay(of: child.id, day: day, in: goals, visiting: next)
        }
    }
}
