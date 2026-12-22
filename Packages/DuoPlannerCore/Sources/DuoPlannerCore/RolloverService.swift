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
}
