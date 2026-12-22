import Foundation

public protocol GoalRepository: Sendable {
    func goals(for periodKey: PeriodKey) async throws -> [Goal]
    func allGoals() async throws -> [Goal]
    func goal(id: UUID) async throws -> Goal?
    func descendants(of id: UUID) async throws -> [Goal]
    func ancestors(of id: UUID) async throws -> [Goal]
    func save(_ goal: Goal) async throws
    func delete(id: UUID) async throws
}
