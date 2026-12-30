import Foundation

public struct GoalTreeRow: Equatable, Sendable, Identifiable {
    public var goal: Goal
    public var depth: Int
    public var parentIsDay: Bool
    public var id: UUID { goal.id }
    public init(goal: Goal, depth: Int, parentIsDay: Bool) { self.goal = goal; self.depth = depth; self.parentIsDay = parentIsDay }
}

public struct GoalRollup: Equatable, Sendable {
    public var progress: Double
    public var percent: Int
    public var done: Int
    public var active: Int
    public var hasActiveDescendants: Bool
}

public enum GoalTreeOutline: Sendable {
    public static func rows(in goals: [Goal]) -> [GoalTreeRow] {
        let ids = Set(goals.map(\.id))
        let roots = goals.filter { isRoot($0, goals, ids) }.sorted(by: GoalCascade.ordered)
        let rootIDs = Set(roots.map(\.id))
        return roots.flatMap { walk($0, 0, false, goals, [], rootIDs) }
    }
    public static func indent(depth: Int, narrow: Bool) -> Double {
        narrow ? Double(min(max(depth, 0), 3) * 8) : Double(max(depth, 0) * 16)
    }
    public static func jumpIndex(for level: TimeframeLevel?, in rows: [GoalTreeRow]) -> Int? {
        guard let level else { return rows.isEmpty ? nil : 0 }
        return rows.firstIndex { $0.goal.level == level }
    }
    public static func missingLevelAnnouncement(for level: TimeframeLevel) -> String { "No \(levelName(level)) goals." }
    public static func levelName(_ level: TimeframeLevel) -> String {
        switch level {
        case .life: "Life"; case .year: "Year"; case .quarter: "Quarter"
        case .month: "Month"; case .week: "Week"; case .day: "Day"
        }
    }

    public static func levelLabel(for row: GoalTreeRow) -> String {
        row.goal.level == .day && row.parentIsDay ? "Day → Day" : levelName(row.goal.level)
    }

    public static func statusName(_ status: GoalStatus) -> String {
        switch status { case .toDo: "To Do"; case .doing: "Doing"; case .done: "Done"; case .cancelled: "Cancelled" }
    }

    public static func rollup(for goal: Goal, in goals: [Goal]) -> GoalRollup {
        let kids = GoalCascade.descendants(of: goal.id, in: goals).filter { $0.status != .cancelled }
        let active = kids.isEmpty ? (goal.status == .cancelled ? 0 : 1) : kids.count
        let done = kids.isEmpty ? (goal.status == .done ? 1 : 0) : kids.filter { $0.status == .done }.count
        let progress = GoalCascade.progress(for: goal.id, in: goals)
        return GoalRollup(progress: progress, percent: Int((progress * 100).rounded()), done: done, active: active, hasActiveDescendants: !kids.isEmpty)
    }

    public static func voiceLabel(for goal: Goal, snap: GoalRollup, levelPhrase: String) -> String {
        "\(goal.title), \(levelPhrase), status \(statusName(goal.status)), \(snap.percent)% complete, \(snap.done) of \(snap.active) active steps done"
    }

    public static func ancestorCrumbs(for goal: Goal, in goals: [Goal]) -> [(id: UUID, label: String)] {
        GoalCascade.ancestors(of: goal.id, in: goals).reversed().map { ancestor in
            (ancestor.id, "\(levelName(ancestor.level)): \(ancestor.title)")
        }
    }

    public static func cancelledDescendantCount(for goal: Goal, in goals: [Goal]) -> Int {
        GoalCascade.descendants(of: goal.id, in: goals).filter { $0.status == .cancelled }.count
    }

    public static func rollupLine(snap: GoalRollup, cancelled: Int) -> String {
        var line = "\(snap.done) of \(snap.active) active steps done"
        if cancelled > 0 { line += " · \(cancelled) Cancelled excluded from denominator" }
        return line
    }

    public static func periodLabel(_ key: PeriodKey, locale: Locale = .current, timeZone: TimeZone = .current) -> String {
        switch key.level {
        case .life: return "Life"
        case .year: return key.rawValue
        case .quarter:
            let parts = key.rawValue.split(separator: "-")
            return parts.count == 2 ? "\(parts[1]) \(parts[0])" : key.rawValue
        case .month: return format(key, "MMM yyyy", locale, timeZone) ?? key.rawValue
        case .week:
            let parts = key.rawValue.split(separator: "-")
            guard parts.count == 2, let week = Int(parts[1].dropFirst()) else { return key.rawValue }
            return "Week \(week), \(parts[0])"
        case .day: return format(key, "EEE, MMM d", locale, timeZone) ?? key.rawValue
        }
    }

    private static func format(_ key: PeriodKey, _ format: String, _ locale: Locale, _ timeZone: TimeZone) -> String? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.locale = locale
        let date: Date?
        if key.level == .month {
            let parts = key.rawValue.split(separator: "-")
            guard parts.count == 2, let year = Int(parts[0]), let month = Int(parts[1]) else { return nil }
            date = calendar.date(from: DateComponents(year: year, month: month, day: 1))
        } else if let parts = key.dayComponents {
            date = calendar.date(from: DateComponents(year: parts.year, month: parts.month, day: parts.day))
        } else { return nil }
        guard let date else { return nil }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = locale
        formatter.timeZone = timeZone
        formatter.dateFormat = format
        return formatter.string(from: date)
    }

    private static func isRoot(_ goal: Goal, _ goals: [Goal], _ ids: Set<UUID>) -> Bool {
        guard let parentID = goal.parentID else { return true }
        guard ids.contains(parentID) else { return true }
        var seen: Set<UUID> = [goal.id]
        var cursor = parentID
        while true {
            guard seen.insert(cursor).inserted else { return true }
            guard let parent = goals.first(where: { $0.id == cursor }) else { return false }
            guard let next = parent.parentID, ids.contains(next) else { return false }
            cursor = next
        }
    }

    private static func walk(_ goal: Goal, _ depth: Int, _ parentIsDay: Bool, _ goals: [Goal], _ visiting: Set<UUID>, _ rootIDs: Set<UUID>) -> [GoalTreeRow] {
        guard !visiting.contains(goal.id) else { return [] }
        var next = visiting
        next.insert(goal.id)
        let kids = GoalCascade.children(of: goal.id, in: goals)
            .filter { !rootIDs.contains($0.id) }
            .flatMap { walk($0, depth + 1, goal.level == .day, goals, next, rootIDs) }
        return [GoalTreeRow(goal: goal, depth: depth, parentIsDay: parentIsDay)] + kids
    }
}
