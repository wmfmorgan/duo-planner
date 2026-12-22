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
            if id == goal.id || !seen.insert(id).inserted { throw GoalCascadeError.cycle }
            cursor = resolvedParentID(of: id, proposed: goal, in: goals)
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
        children(of: id, in: goals).flatMap { [$0] + descendants(of: $0.id, in: goals) }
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

    private static func progress(for goalID: UUID, in goals: [Goal], visiting: Set<UUID>) -> Double {
        guard let goal = goals.first(where: { $0.id == goalID }), !visiting.contains(goalID) else { return 0 }
        let activeChildren = children(of: goalID, in: goals).filter { $0.status != .archived }
        if activeChildren.isEmpty { return goal.status == .completed ? 1 : 0 }
        var next = visiting
        next.insert(goalID)
        let total = activeChildren.reduce(0.0) { $0 + progress(for: $1.id, in: goals, visiting: next) }
        return total / Double(activeChildren.count)
    }

    private static func resolvedParentID(of id: UUID, proposed goal: Goal, in goals: [Goal]) -> UUID? {
        id == goal.id ? goal.parentID : goals.first(where: { $0.id == id })?.parentID
    }

    private static func ordered(_ lhs: Goal, _ rhs: Goal) -> Bool {
        lhs.sortOrder != rhs.sortOrder ? lhs.sortOrder < rhs.sortOrder : lhs.title < rhs.title
    }
}
