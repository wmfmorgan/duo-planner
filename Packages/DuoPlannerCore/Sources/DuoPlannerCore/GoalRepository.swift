import Foundation

public protocol GoalRepository: Sendable {
    func goals(for periodKey: PeriodKey) async throws -> [Goal]
    func allGoals() async throws -> [Goal]
    func goal(id: UUID) async throws -> Goal?
    func descendants(of id: UUID) async throws -> [Goal]
    func ancestors(of id: UUID) async throws -> [Goal]
    func save(_ goal: Goal) async throws
    func saveAll(_ goals: [Goal]) async throws
    func delete(id: UUID) async throws
    func goals(matching filter: GoalFilter) async throws -> [Goal]
    func deleteSubtree(id: UUID) async throws
}

extension GoalRepository {
    public func goals(matching filter: GoalFilter) async throws -> [Goal] {
        let goals = try await allGoals()
        return goals.filter { goal in
            if let domain = filter.domain, GoalCascade.resolvedDomain(of: goal.id, in: goals) != domain { return false }
            if let status = filter.status, goal.status != status { return false }
            if let level = filter.level, goal.level != level { return false }
            if let tag = filter.tag, !goal.tags.contains(tag) { return false }
            if let query = filter.query, !query.isEmpty, !goal.title.localizedCaseInsensitiveContains(query) {
                return false
            }
            return true
        }.sorted(by: GoalCascade.ordered)
    }

    public func saveAll(_ goals: [Goal]) async throws {
        for goal in goals { try await save(goal) }
    }

    public func deleteSubtree(id: UUID) async throws {
        for goal in GoalCascade.subtree(of: id, in: try await allGoals()).reversed() {
            try await delete(id: goal.id)
        }
    }
}
