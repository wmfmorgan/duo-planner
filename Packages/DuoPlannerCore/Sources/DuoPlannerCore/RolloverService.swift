import Foundation

public struct DefaultRolloverService: RolloverService {
    private let store: any RolloverStore

    public init(store: any RolloverStore) {
        self.store = store
    }

    public func runRollover(today: PeriodKey) async throws -> [Goal] {
        let moved = RolloverPlanner.plan(goals: try await store.allGoals(), today: today)
        guard !moved.isEmpty else { return [] }
        try await store.applyPeriodMoves(moved)
        return moved
    }

    public func apply(_ choice: RolloverChoice, to goalID: UUID, today: PeriodKey) async throws {
        guard let goal = try await store.goal(id: goalID) else { return }
        if choice == .cancel {
            try await store.applyPeriodMoves([RolloverPlanner.apply(.cancel, to: goal, today: today)])
            return
        }
        let goals = try await store.allGoals()
        try await store.applyPeriodMoves(RolloverPlanner.moves(for: choice, goal: goal, today: today, in: goals))
    }

    public func applyReview(_ choices: [UUID: RolloverChoice], today: PeriodKey) async throws {
        guard !choices.isEmpty else { return }
        let goals = try await store.allGoals()
        let pending = RolloverPlanner.pendingReview(in: goals, today: today)
        let pendingByID = Dictionary(uniqueKeysWithValues: pending.map { ($0.id, $0) })
        let explicitIDs = Set(choices.keys)
        let plan = RolloverReviewResolver.resolvedPlan(pending: pending, ownChoices: choices)
            .filter { goal, _ in
                isCoveredByExplicitChoice(goal, pendingByID: pendingByID, explicitIDs: explicitIDs)
            }
        let rewritten = plan.map { RolloverPlanner.apply($0.1, to: $0.0, today: today) }
        guard !rewritten.isEmpty else { return }
        try await store.applyPeriodMoves(rewritten)
    }

    private func isCoveredByExplicitChoice(
        _ goal: Goal,
        pendingByID: [UUID: Goal],
        explicitIDs: Set<UUID>
    ) -> Bool {
        var cursor: UUID? = goal.id
        var seen: Set<UUID> = []
        while let current = cursor, seen.insert(current).inserted {
            if explicitIDs.contains(current) {
                return true
            }
            cursor = pendingByID[current]?.parentID
        }
        return false
    }
}
