import Foundation

public struct GoalTreeRow: Equatable, Sendable, Identifiable {
    public var goal: Goal
    public var depth: Int
    public var parentIsDay: Bool
    public var id: UUID { goal.id }
    public init(goal: Goal, depth: Int, parentIsDay: Bool) {
        self.goal = goal; self.depth = depth; self.parentIsDay = parentIsDay
    }
}

public enum GoalTreeOutline: Sendable {
    public static func rows(in goals: [Goal]) -> [GoalTreeRow] {
        let ids = Set(goals.map(\.id))
        return goals.filter { $0.parentID.map { !ids.contains($0) } ?? true }
            .sorted(by: GoalCascade.ordered)
            .flatMap { walk($0, depth: 0, parentIsDay: false, in: goals, visiting: []) }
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

    private static func walk(_ goal: Goal, depth: Int, parentIsDay: Bool, in goals: [Goal], visiting: Set<UUID>) -> [GoalTreeRow] {
        guard !visiting.contains(goal.id) else { return [] }
        var next = visiting; next.insert(goal.id)
        let kids = GoalCascade.children(of: goal.id, in: goals).flatMap {
            walk($0, depth: depth + 1, parentIsDay: goal.level == .day, in: goals, visiting: next)
        }
        return [GoalTreeRow(goal: goal, depth: depth, parentIsDay: parentIsDay)] + kids
    }
}
