import Foundation

public enum GoalEditing: Sendable {
    public static let maxTreeDepth = 6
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
        switch parentLevel {
        case .life: .year
        case .year: .quarter
        case .quarter: .month
        case .month: .week
        case .week, .day: .day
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

    public static func clampPeriod(_ period: PeriodKey, into parent: PeriodKey) -> PeriodKey {
        if parent == .life || parent.contains(period) { return period }
        if parent.level == .day && period.level == .day { return parent }
        guard let first = firstPeriod(of: period.level, inside: parent),
              let last = lastPeriod(of: period.level, inside: parent) else { return period }
        // rawValue comparison relies on zero-padded ISO formatting for same-level PeriodKeys.
        return period.rawValue < first.rawValue ? first : last
    }

    public static func dateSpan(for period: PeriodKey, locale: Locale = .current, timeZone: TimeZone = .current) -> String? {
        guard period.level != .life, period.level != .day, let bounds = dayBounds(of: period, timeZone: timeZone) else { return nil }
        let base = Date.FormatStyle(locale: locale, timeZone: timeZone).month(.abbreviated).day()
        return "\(bounds.start.formatted(bounds.sameYear ? base : base.year())) – \(bounds.end.formatted(base.year()))"
    }

    public static func dayRange(within parent: PeriodKey?, calendar: Calendar = .gregorianLocal) -> ClosedRange<Date>? {
        guard let parent, parent.level != .life, let bounds = dayBounds(of: parent, timeZone: calendar.timeZone) else { return nil }
        return bounds.start...bounds.end
    }

    public static func isLevelAllowed(_ level: TimeframeLevel, parent: Goal?) -> Bool {
        guard let parent else { return true }
        if parent.level == .day { return level == .day }
        return parent.level < level
    }

    public static func levelRestrictionNote(for parent: Goal?) -> String? {
        guard let parent else { return nil }
        let parentName = GoalTreeOutline.levelName(parent.level)
        let next = childLevel(under: parent.level)
        if next == .day {
            return "Its parent is a \(parentName) goal, so it must be a Day goal."
        }
        return "Its parent is a \(parentName) goal, so it must be \(GoalTreeOutline.levelName(next)) or lower."
    }

    public static func retargetPeriod(from oldPeriod: PeriodKey, to newLevel: TimeframeLevel, parent: Goal?, today: PeriodKey) -> PeriodKey {
        if newLevel == .life { return .life }
        if let parent, parent.level == .day && newLevel == .day { return parent.periodKey }
        let candidate = currentPeriod(for: newLevel, containing: firstPeriod(of: .day, inside: oldPeriod) ?? today)
        return parent.map { clampPeriod(candidate, into: $0.periodKey) } ?? candidate
    }

    public static func incompatibleChildren(of goal: Goal, newLevel: TimeframeLevel, newPeriod: PeriodKey, in goals: [Goal]) -> [Goal] {
        GoalCascade.children(of: goal.id, in: goals).filter { child in
            let levelAllowed = (newLevel == .day && child.level == .day) || newLevel < child.level
            guard levelAllowed else { return true }
            let movesWithParent = goal.level == .day && newLevel == .day && child.level == .day && child.periodKey == goal.periodKey
            if movesWithParent { return false }
            let sameDayPair = newLevel == .day && child.level == .day
            let periodFits = sameDayPair
                ? (child.periodKey == newPeriod || child.rolledOverFromPeriodKey == newPeriod)
                : (newPeriod.contains(child.periodKey) || (child.level == .day && child.rolledOverFromPeriodKey.map(newPeriod.contains) == true))
            return !periodFits
        }
    }

    public static func incompatibleChildrenNote(level: TimeframeLevel, count: Int) -> String? {
        guard count > 0 else { return nil }
        let noun = count == 1 ? "1 sub-goal" : "\(count) sub-goals"
        return "Can't change to \(GoalTreeOutline.levelName(level)): \(noun) wouldn't fit."
    }

    public static func validParents(for goal: Goal, level: TimeframeLevel, period: PeriodKey, in goals: [Goal]) -> [Goal] {
        let descendants = Set(GoalCascade.descendants(of: goal.id, in: goals).map(\.id))
        let height = subtreeHeight(of: goal.id, in: goals, visiting: [goal.id])
        return goals.filter { candidate in
            let notCycle = candidate.id != goal.id && !descendants.contains(candidate.id)
            let statusAllowed = candidate.status != .cancelled || candidate.id == goal.parentID
            let sameDayPair = candidate.level == .day && level == .day
            let levelAllowed = sameDayPair || candidate.level < level
            guard notCycle, statusAllowed, levelAllowed else { return false }
            let periodFits = sameDayPair
                ? (candidate.periodKey == period || (candidate.id == goal.parentID && goal.rolledOverFromPeriodKey == candidate.periodKey))
                : (candidate.periodKey.contains(period) || (level == .day && goal.rolledOverFromPeriodKey.map(candidate.periodKey.contains) == true))
            let depthFits = GoalCascade.ancestors(of: candidate.id, in: goals).count + 1 + height <= maxTreeDepth
            return periodFits && depthFits
        }.sorted { $0.level != $1.level ? $0.level < $1.level : GoalCascade.ordered($0, $1) }
    }

    public static func reparentPeriod(_ period: PeriodKey, into parent: Goal?) -> (period: PeriodKey, moved: Bool) {
        guard let parent else { return (period, false) }
        if parent.level == .day && period.level == .day {
            return (parent.periodKey, parent.periodKey != period)
        }
        if parent.periodKey.contains(period) { return (period, false) }
        let clamped = clampPeriod(period, into: parent.periodKey)
        return (clamped, clamped != period)
    }

    public static func sameDaySubGoals(of goal: Goal, in goals: [Goal]) -> [Goal] {
        guard goal.level == .day else { return [] }
        return collectSameDay(of: goal.id, day: goal.periodKey, in: goals, visiting: [goal.id])
    }

    public static func sameDayMoveNote(count: Int) -> String? {
        guard count > 0 else { return nil }
        if count == 1 { return "1 sub-goal on this day will move with it." }
        return "\(count) sub-goals on this day will move with it."
    }

    public static func editedGoals(
        original: Goal,
        title: String,
        level: TimeframeLevel,
        period: PeriodKey,
        parentID: UUID?,
        in goals: [Goal],
        now: Date = Date()
    ) -> [Goal] {
        var updated = original
        updated.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.level = level
        updated.periodKey = period
        updated.parentID = parentID
        updated.updatedAt = now
        if parentID != nil { updated.domain = nil }
        guard original.level == .day && level == .day && period != original.periodKey else { return [updated] }
        return [updated] + sameDaySubGoals(of: original, in: goals).map { child in
            var moved = child
            moved.periodKey = period
            moved.updatedAt = now
            return moved
        }
    }

    public static func periodMovedNote(_ period: PeriodKey) -> String {
        "Period moves to \(GoalTreeOutline.periodLabel(period)) to fit the new parent."
    }

    public static func parentListNote(level: TimeframeLevel, period: PeriodKey) -> String {
        if level == .day {
            return "Only goals whose period contains \(GoalTreeOutline.periodLabel(period)) are listed."
        }
        return "Only goals above \(GoalTreeOutline.levelName(level)) whose period contains \(GoalTreeOutline.periodLabel(period)) are listed."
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

    private static func dayBounds(of period: PeriodKey, timeZone: TimeZone) -> (start: Date, end: Date, sameYear: Bool)? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        guard let first = firstPeriod(of: .day, inside: period)?.dayComponents,
              let last = lastPeriod(of: .day, inside: period)?.dayComponents,
              let start = calendar.date(from: DateComponents(year: first.year, month: first.month, day: first.day)),
              let end = calendar.date(from: DateComponents(year: last.year, month: last.month, day: last.day))
        else { return nil }
        return (start, end, first.year == last.year)
    }

    private static func subtreeHeight(of id: UUID, in goals: [Goal], visiting: Set<UUID>) -> Int {
        GoalCascade.children(of: id, in: goals).reduce(0) { deepest, child in
            guard !visiting.contains(child.id) else { return deepest }
            return max(deepest, 1 + subtreeHeight(of: child.id, in: goals, visiting: visiting.union([child.id])))
        }
    }

    private static func collectSameDay(of id: UUID, day: PeriodKey, in goals: [Goal], visiting: Set<UUID>) -> [Goal] {
        GoalCascade.children(of: id, in: goals).flatMap { child -> [Goal] in
            guard child.level == .day, child.periodKey == day, !visiting.contains(child.id) else { return [] }
            return [child] + collectSameDay(of: child.id, day: day, in: goals, visiting: visiting.union([child.id]))
        }
    }
}
