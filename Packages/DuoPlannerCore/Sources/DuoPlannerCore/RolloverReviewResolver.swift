import Foundation

public enum RolloverReviewResolver: Sendable {
    public static func resolvedChoices(
        pending: [Goal],
        ownChoices: [UUID: RolloverChoice]
    ) -> [UUID: RolloverChoice] {
        let pendingByID = Dictionary(uniqueKeysWithValues: pending.map { ($0.id, $0) })
        var resolved: [UUID: RolloverChoice] = [:]
        for goal in parentsFirst(pending) {
            if let own = ownChoices[goal.id] {
                resolved[goal.id] = own
                continue
            }
            guard let parentID = goal.parentID, pendingByID[parentID] != nil else {
                resolved[goal.id] = .keepToday
                continue
            }
            switch resolved[parentID] ?? .keepToday {
            case .keepToday, .tomorrow:
                resolved[goal.id] = resolved[parentID] ?? .keepToday
            case .cancel:
                resolved[goal.id] = .keepToday
            }
        }
        return resolved
    }

    public static func parentsFirst(_ goals: [Goal]) -> [Goal] {
        goals.sorted { lhs, rhs in
            let left = depth(of: lhs, in: goals)
            let right = depth(of: rhs, in: goals)
            if left != right { return left < right }
            return GoalCascade.ordered(lhs, rhs)
        }
    }

    private static func depth(of goal: Goal, in goals: [Goal]) -> Int {
        let byID = Dictionary(uniqueKeysWithValues: goals.map { ($0.id, $0) })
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
