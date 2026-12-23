import Foundation
import Testing
@testable import DuoPlannerCore

@Test func rolloverPlanMovesDayDescendantsSharingTheOldPeriod() throws {
    let today = try #require(PeriodKey(rawValue: "2026-04-04"))
    let yesterday = try #require(PeriodKey(rawValue: "2026-04-03"))
    let parent = Goal(title: "Parent", periodKey: yesterday, status: .doing)
    var child = Goal(title: "Done child", periodKey: yesterday, parentID: parent.id, status: .done)
    child.rolledOverFromPeriodKey = PeriodKey(rawValue: "2026-04-01")
    let moved = RolloverPlanner.plan(goals: [parent, child], today: today)
    #expect(Set(moved.map(\.id)) == Set([parent.id, child.id]))
    #expect(moved.allSatisfy { $0.periodKey == today })
    #expect(moved.first { $0.id == parent.id }?.rolledOverFromPeriodKey == yesterday)
    #expect(moved.first { $0.id == child.id }?.rolledOverFromPeriodKey?.rawValue == "2026-04-01")
}

@Test func defaultRolloverServiceIsIdempotentAndApplyLoadsByID() async throws {
    let today = try #require(PeriodKey(rawValue: "2026-04-04"))
    let past = Goal(
        title: "Past",
        periodKey: try #require(PeriodKey(rawValue: "2026-04-03")),
        status: .doing
    )
    let store = MemoryRolloverStore(goals: [past])
    let service = DefaultRolloverService(store: store)

    let first = try await service.runRollover(today: today)
    #expect(first.map(\.id) == [past.id])
    #expect(first[0].periodKey == today)
    let second = try await service.runRollover(today: today)
    #expect(second.isEmpty)

    try await service.apply(.tomorrow, to: past.id, today: today)
    let afterTomorrow = try await store.goal(id: past.id)
    #expect(afterTomorrow?.periodKey.rawValue == "2026-04-05")
    try await service.apply(.cancel, to: past.id, today: today)
    let cancelled = try await store.goal(id: past.id)
    #expect(cancelled?.status == .cancelled)
}

private actor MemoryRolloverStore: RolloverStore {
    private var stored: [UUID: Goal]

    init(goals: [Goal]) {
        stored = Dictionary(uniqueKeysWithValues: goals.map { ($0.id, $0) })
    }

    func rolloverCandidates(today: PeriodKey) async throws -> [Goal] {
        RolloverPlanner.candidates(in: Array(stored.values), today: today)
    }

    func applyPeriodMoves(_ goals: [Goal]) async throws {
        for goal in goals { stored[goal.id] = goal }
    }

    func goal(id: UUID) async throws -> Goal? { stored[id] }

    func allGoals() async throws -> [Goal] { Array(stored.values) }
}
