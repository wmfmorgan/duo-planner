import Foundation

public enum GoalCascadeError: Error, Equatable, Sendable {
    case selfParent
    case cycle
    case invalidLevel
    case periodNotContained
    case parentNotFound
}

public enum GoalCascade: Sendable {
    public static func validate(_ goal: Goal, in goals: [Goal]) throws {
        guard let parentID = goal.parentID else { return }
        if parentID == goal.id { throw GoalCascadeError.selfParent }
        guard let parent = goals.first(where: { $0.id == parentID }) else { throw GoalCascadeError.parentNotFound }
        var cursor: UUID? = parentID
        var seen: Set<UUID> = [goal.id]
        while let id = cursor {
            if !seen.insert(id).inserted { throw GoalCascadeError.cycle }
            cursor = goals.first(where: { $0.id == id })?.parentID
        }
        guard parent.level < goal.level else { throw GoalCascadeError.invalidLevel }
        guard parent.periodKey.contains(goal.periodKey) else { throw GoalCascadeError.periodNotContained }
    }

    public static func progress(for goalID: UUID, in goals: [Goal]) -> Double {
        progress(for: goalID, in: goals, visiting: [])
    }

    public static func children(of id: UUID, in goals: [Goal]) -> [Goal] {
        goals.filter { $0.parentID == id }.sorted(by: ordered)
    }

    public static func descendants(of id: UUID, in goals: [Goal]) -> [Goal] {
        descendants(of: id, in: goals, visiting: [id])
    }

    public static func ordered(_ lhs: Goal, _ rhs: Goal) -> Bool {
        if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
        if lhs.title != rhs.title { return lhs.title < rhs.title }
        return lhs.id.uuidString < rhs.id.uuidString
    }

    public static func ancestors(of id: UUID, in goals: [Goal]) -> [Goal] {
        var chain: [Goal] = []
        var cursor = goals.first(where: { $0.id == id })?.parentID
        var seen: Set<UUID> = [id]
        while let parentID = cursor, seen.insert(parentID).inserted,
              let parent = goals.first(where: { $0.id == parentID }) {
            chain.append(parent)
            cursor = parent.parentID
        }
        return chain
    }

    public static func ancestorChain(of id: UUID, in goals: [Goal]) -> [Goal] {
        guard let goal = goals.first(where: { $0.id == id }) else { return [] }
        return [goal] + ancestors(of: id, in: goals)
    }

    /// Parent-level active goals whose period contains `period`.
    nonisolated public static func pinnedGoals(for period: PeriodKey, in goals: [Goal]) -> [Goal] {
        goals.filter { goal in
            goal.status != .archived && goal.periodKey != period && goal.periodKey.contains(period)
        }.sorted { lhs, rhs in
            if lhs.level != rhs.level { return lhs.level < rhs.level }
            return ordered(lhs, rhs)
        }
    }

    /// Goals that can parent `goal` under cascade rules, including skipped levels.
    nonisolated public static func parentCandidates(for goal: Goal, in goals: [Goal]) -> [Goal] {
        goals.filter { candidate in
            guard candidate.id != goal.id, candidate.status != .archived else { return false }
            var linked = goal
            linked.parentID = candidate.id
            return (try? validate(linked, in: goals)) != nil
        }.sorted(by: ordered)
    }

    nonisolated public static func rollup(for period: PeriodKey, in goals: [Goal]) -> PeriodRollup {
        let periodGoals = goals.filter { $0.periodKey == period && $0.status != .archived }
        let rolled = periodGoals.isEmpty ? 0 :
            periodGoals.map { progress(for: $0.id, in: goals) }.reduce(0, +) / Double(periodGoals.count)
        return PeriodRollup(period: period, goalCount: periodGoals.count, progress: rolled)
    }

    private static func descendants(of id: UUID, in goals: [Goal], visiting: Set<UUID>) -> [Goal] {
        children(of: id, in: goals).flatMap { child in
            guard !visiting.contains(child.id) else { return [Goal]() }
            var next = visiting
            next.insert(child.id)
            return [child] + descendants(of: child.id, in: goals, visiting: next)
        }
    }

    private static func progress(for goalID: UUID, in goals: [Goal], visiting: Set<UUID>) -> Double {
        guard let goal = goals.first(where: { $0.id == goalID }), !visiting.contains(goalID) else { return 0 }
        let activeChildren = children(of: goalID, in: goals).filter { $0.status != .archived }
        if activeChildren.isEmpty { return goal.status == .completed ? 1 : 0 }
        var next = visiting
        next.insert(goalID)
        let total = activeChildren.reduce(0.0) { $0 + progress(for: $1.id, in: goals, visiting: next) }
        return total / Double(activeChildren.count)
    }
}
