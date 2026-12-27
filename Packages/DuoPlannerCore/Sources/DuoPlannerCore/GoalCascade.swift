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
        try validateStructure(goal, in: goals)
        try validatePeriod(goal, in: goals)
    }

    public static func validateSave(_ goal: Goal, replacing stored: Goal?, in goals: [Goal]) throws {
        try validateStructure(goal, in: goals)
        if stored == nil || goal.parentID != stored?.parentID || goal.periodKey != stored?.periodKey {
            try validatePeriod(goal, in: goals)
        }
        let directChildren = goals.filter { $0.parentID == goal.id }
        let checkChildPeriods =
            (stored != nil && goal.periodKey != stored?.periodKey)
            || (stored == nil && !directChildren.isEmpty)
        for child in directChildren {
            try validateStructure(child, in: goals)
            if checkChildPeriods {
                try validatePeriod(child, in: goals)
            }
        }
    }

    private static func validateStructure(_ goal: Goal, in goals: [Goal]) throws {
        guard let parentID = goal.parentID else { return }
        if parentID == goal.id { throw GoalCascadeError.selfParent }
        guard let parent = goals.first(where: { $0.id == parentID }) else { throw GoalCascadeError.parentNotFound }
        var cursor: UUID? = parentID
        var seen: Set<UUID> = [goal.id]
        while let id = cursor {
            if !seen.insert(id).inserted { throw GoalCascadeError.cycle }
            cursor = goals.first(where: { $0.id == id })?.parentID
        }
        let dayToDay = parent.level == .day && goal.level == .day
        guard dayToDay || parent.level < goal.level else { throw GoalCascadeError.invalidLevel }
    }

    private static func validatePeriod(_ goal: Goal, in goals: [Goal]) throws {
        guard let parentID = goal.parentID,
              let parent = goals.first(where: { $0.id == parentID }) else { return }
        guard periodFits(parent: parent, goal: goal) else { throw GoalCascadeError.periodNotContained }
    }

    private static func periodFits(parent: Goal, goal: Goal) -> Bool {
        if fits(parent: parent, period: goal.periodKey, childLevel: goal.level) { return true }
        guard goal.level == .day, let origin = goal.rolledOverFromPeriodKey else { return false }
        return fits(parent: parent, period: origin, childLevel: .day)
    }

    private static func fits(parent: Goal, period: PeriodKey, childLevel: TimeframeLevel) -> Bool {
        if parent.level == .day && childLevel == .day { return parent.periodKey == period }
        return parent.periodKey.contains(period)
    }

    public static func progress(for goalID: UUID, in goals: [Goal]) -> Double {
        ProgressRollupCalculator.progress(for: goalID, in: goals)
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

    public static func resolvedDomain(of id: UUID, in goals: [Goal]) -> LifeDomain? {
        ancestorChain(of: id, in: goals).last?.domain
    }

    public static func applyingChildDefaults(_ child: Goal, from parent: Goal) -> Goal {
        var next = child
        if next.goalDescription == nil { next.goalDescription = parent.goalDescription }
        if next.motivation == nil { next.motivation = parent.motivation }
        if next.tags.isEmpty { next.tags = parent.tags }
        next.domain = nil
        return next
    }

    public static func subtree(of id: UUID, in goals: [Goal]) -> [Goal] {
        guard let goal = goals.first(where: { $0.id == id }) else { return [] }
        return [goal] + descendants(of: id, in: goals)
    }

    public static func descendantCount(of id: UUID, in goals: [Goal]) -> Int {
        descendants(of: id, in: goals).count
    }

    /// Parent-level active goals whose period contains `period`.
    nonisolated public static func pinnedGoals(for period: PeriodKey, in goals: [Goal]) -> [Goal] {
        goals.filter { goal in
            goal.status != .cancelled && goal.periodKey != period && goal.periodKey.contains(period)
        }.sorted { lhs, rhs in
            if lhs.level != rhs.level { return lhs.level < rhs.level }
            return ordered(lhs, rhs)
        }
    }

    /// Goals that can parent `goal` under cascade rules, including skipped levels.
    nonisolated public static func parentCandidates(for goal: Goal, in goals: [Goal]) -> [Goal] {
        var candidates = goals.filter { candidate in
            guard candidate.id != goal.id, candidate.status != .cancelled else { return false }
            var linked = goal
            linked.parentID = candidate.id
            return (try? validate(linked, in: goals)) != nil
        }
        if let parentID = goal.parentID,
           let currentParent = goals.first(where: { $0.id == parentID }),
           !candidates.contains(where: { $0.id == parentID }) {
            candidates.append(currentParent)
        }
        return candidates.sorted(by: ordered)
    }

    nonisolated public static func rollup(for period: PeriodKey, in goals: [Goal]) -> PeriodRollup {
        let periodGoals = goals.filter { $0.periodKey == period && $0.status != .cancelled }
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
}
