import Foundation

public enum RolloverReviewResolver: Sendable {
    public static func resolvedChoices(
        pending: [Goal],
        ownChoices: [UUID: RolloverChoice]
    ) -> [UUID: RolloverChoice] {
        Dictionary(uniqueKeysWithValues: resolvedPlan(pending: pending, ownChoices: ownChoices).map { ($0.0.id, $0.1) })
    }

    public static func resolvedPlan(
        pending: [Goal],
        ownChoices: [UUID: RolloverChoice]
    ) -> [(Goal, RolloverChoice)] {
        let pendingByID = Dictionary(uniqueKeysWithValues: pending.map { ($0.id, $0) })
        var resolved: [UUID: RolloverChoice] = [:]
        var plan: [(Goal, RolloverChoice)] = []
        for goal in parentsFirst(pending) {
            let choice: RolloverChoice
            if let own = ownChoices[goal.id] {
                choice = own
            } else if let parentID = goal.parentID, pendingByID[parentID] != nil {
                let inherited = resolved[parentID] ?? .keepToday
                choice = inherited == .cancel ? .keepToday : inherited
            } else {
                choice = .keepToday
            }
            resolved[goal.id] = choice
            plan.append((goal, choice))
        }
        return plan
    }

    public static func parentsFirst(_ goals: [Goal]) -> [Goal] {
        let byID = Dictionary(uniqueKeysWithValues: goals.map { ($0.id, $0) })
        let depths = Dictionary(uniqueKeysWithValues: goals.map { ($0.id, depth(of: $0, byID: byID)) })
        return goals.sorted { lhs, rhs in
            let left = depths[lhs.id] ?? 0
            let right = depths[rhs.id] ?? 0
            if left != right { return left < right }
            return GoalCascade.ordered(lhs, rhs)
        }
    }

    private static func depth(of goal: Goal, byID: [UUID: Goal]) -> Int {
        var depth = 0
        var cursor = goal.parentID
        var seen: Set<UUID> = [goal.id]
        while let id = cursor, seen.insert(id).inserted, let parent = byID[id] {
            depth += 1
            cursor = parent.parentID
        }
        return depth
    }
}