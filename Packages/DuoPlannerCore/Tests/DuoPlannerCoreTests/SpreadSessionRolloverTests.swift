import Foundation
import Testing
@testable import DuoPlannerCore

@MainActor
@Test func dayLoadRollsOverPastDueGoalsAndCountsPendingReview() async throws {
    let today = try #require(PeriodKey(rawValue: "2026-04-04"))
    let repo = MemoryGoalRepository()
    let past = Goal(title: "Past", periodKey: try #require(PeriodKey(rawValue: "2026-04-03")), status: .doing)
    try await repo.save(past)
    let session = SpreadSession(
        repository: repo,
        calendar: StubCalendarEventProvider(status: .denied),
        rollover: DefaultRolloverService(store: MemoryRolloverStore(repo: repo))
    )
    await session.load(period: today)
    #expect(session.goals.map(\.id) == [past.id])
    #expect(session.goals.first?.periodKey == today)
    #expect(session.goals.first?.rolloverReviewDay == today)
    #expect(session.pendingReviewCount == 1)
    #expect(session.lastErrorMessage == nil)
    #expect(session.lastRolloverCheckedAt != nil)
}

@MainActor
@Test func lastCheckedUpdatesOnlyAfterSuccessfulRollover() async throws {
    let today = try #require(PeriodKey(rawValue: "2026-04-04"))
    let repo = MemoryGoalRepository()
    let session = SpreadSession(
        repository: repo,
        calendar: StubCalendarEventProvider(status: .denied),
        rollover: DefaultRolloverService(store: MemoryRolloverStore(repo: repo))
    )
    #expect(session.lastRolloverCheckedAt == nil)
    await session.load(period: today)
    #expect(session.lastRolloverCheckedAt != nil)
    #expect(session.lastErrorMessage == nil)
}

@MainActor
@Test func failedRolloverLeavesLastCheckedAndSetsError() async throws {
    let today = try #require(PeriodKey(rawValue: "2026-04-04"))
    let repo = MemoryGoalRepository()
    let session = SpreadSession(
        repository: repo,
        calendar: StubCalendarEventProvider(status: .denied),
        rollover: FailingRolloverService()
    )
    await session.load(period: today)
    #expect(session.lastRolloverCheckedAt == nil)
    #expect(session.lastErrorMessage == SpreadSession.rolloverErrorMessage)
}

@MainActor
@Test func pendingReviewCountDropsWhenListedGoalIsDoneOrCancelled() async throws {
    let today = try #require(PeriodKey(rawValue: "2026-04-04"))
    let repo = MemoryGoalRepository()
    var first = Goal(title: "One", periodKey: today, status: .toDo, sortOrder: 0)
    first.rolloverReviewDay = today
    var second = Goal(title: "Two", periodKey: today, status: .doing, sortOrder: 1)
    second.rolloverReviewDay = today
    try await repo.save(first)
    try await repo.save(second)
    let session = SpreadSession(repository: repo, calendar: StubCalendarEventProvider(status: .denied))
    await session.load(period: today)
    #expect(session.pendingReviewCount == 2)
    await session.setStatus(first, to: .done, period: today)
    #expect(session.pendingReviewCount == 1)
    await session.setStatus(second, to: .cancelled, period: today)
    #expect(session.pendingReviewCount == 0)
}

@MainActor
@Test func applyReviewWithoutRolloverSetsErrorMessage() async throws {
    let today = try #require(PeriodKey(rawValue: "2026-04-04"))
    let repo = MemoryGoalRepository()
    var pending = Goal(title: "Pending", periodKey: today, status: .doing)
    pending.rolloverReviewDay = today
    try await repo.save(pending)
    let session = SpreadSession(repository: repo, calendar: StubCalendarEventProvider(status: .denied))
    await session.load(period: today)
    await session.applyReview([pending.id: .tomorrow], period: today)
    #expect(session.lastErrorMessage == SpreadSession.applyReviewErrorMessage)
    let stored = try await repo.goal(id: pending.id)
    #expect(stored?.periodKey == today)
    #expect(stored?.rolloverReviewDay == today)
}

@MainActor
@Test func rolloverFailureStillLoadsTodayGoals() async throws {
    let today = try #require(PeriodKey(rawValue: "2026-04-04"))
    let repo = MemoryGoalRepository()
    let goal = Goal(title: "Stay", periodKey: today)
    try await repo.save(goal)
    let session = SpreadSession(
        repository: repo,
        calendar: StubCalendarEventProvider(status: .denied),
        rollover: FailingRolloverService()
    )
    await session.load(period: today)
    #expect(session.goals.map(\.id) == [goal.id])
    #expect(session.lastErrorMessage == SpreadSession.rolloverErrorMessage)
    #expect(session.lastRolloverCheckedAt == nil)
    #expect(session.pendingReviewCount == 0)
}

@MainActor
@Test func nonDayLoadDoesNotRunRollover() async throws {
    let week = try #require(PeriodKey(rawValue: "2026-W14"))
    let repo = MemoryGoalRepository()
    let past = Goal(title: "Past", periodKey: try #require(PeriodKey(rawValue: "2026-04-03")), status: .doing)
    try await repo.save(past)
    let service = CountingRolloverService(store: MemoryRolloverStore(repo: repo))
    let session = SpreadSession(
        repository: repo,
        calendar: StubCalendarEventProvider(status: .denied),
        rollover: service
    )
    await session.load(period: week)
    #expect(await service.runs == 0)
    #expect(session.pendingReviewCount == 0)
    let stored = try await repo.goal(id: past.id)
    #expect(stored?.periodKey.rawValue == "2026-04-03")
}

@MainActor
@Test func secondDayLoadIsIdempotent() async throws {
    let today = try #require(PeriodKey(rawValue: "2026-04-04"))
    let repo = MemoryGoalRepository()
    let past = Goal(title: "Past", periodKey: try #require(PeriodKey(rawValue: "2026-04-03")), status: .toDo)
    try await repo.save(past)
    let session = SpreadSession(
        repository: repo,
        calendar: StubCalendarEventProvider(status: .denied),
        rollover: DefaultRolloverService(store: MemoryRolloverStore(repo: repo))
    )
    await session.load(period: today)
    await session.load(period: today)
    #expect(session.goals.count == 1)
    #expect(session.pendingReviewCount == 1)
}

private actor MemoryGoalRepository: GoalRepository {
    private var stored: [UUID: Goal] = [:]
    func goals(for periodKey: PeriodKey) async throws -> [Goal] { stored.values.filter { $0.periodKey == periodKey } }
    func allGoals() async throws -> [Goal] { Array(stored.values) }
    func goal(id: UUID) async throws -> Goal? { stored[id] }
    func descendants(of id: UUID) async throws -> [Goal] { GoalCascade.descendants(of: id, in: Array(stored.values)) }
    func ancestors(of id: UUID) async throws -> [Goal] { GoalCascade.ancestors(of: id, in: Array(stored.values)) }
    func save(_ goal: Goal) async throws { stored[goal.id] = goal }
    func delete(id: UUID) async throws { stored.removeValue(forKey: id) }
}

private actor MemoryRolloverStore: RolloverStore {
    let repo: MemoryGoalRepository
    init(repo: MemoryGoalRepository) { self.repo = repo }
    func rolloverCandidates(today: PeriodKey) async throws -> [Goal] {
        RolloverPlanner.candidates(in: try await repo.allGoals(), today: today)
    }
    func applyPeriodMoves(_ goals: [Goal]) async throws {
        for goal in goals { try await repo.save(goal) }
    }
    func goal(id: UUID) async throws -> Goal? { try await repo.goal(id: id) }
    func allGoals() async throws -> [Goal] { try await repo.allGoals() }
}

private struct FailingRolloverService: RolloverService {
    func runRollover(today: PeriodKey) async throws -> [Goal] { throw GoalCascadeError.parentNotFound }
    func apply(_ choice: RolloverChoice, to goalID: UUID, today: PeriodKey) async throws {}
    func applyReview(_ choices: [UUID: RolloverChoice], today: PeriodKey) async throws {
        throw GoalCascadeError.parentNotFound
    }
}

private actor CountingRolloverService: RolloverService {
    let store: MemoryRolloverStore
    var runs = 0
    init(store: MemoryRolloverStore) { self.store = store }
    func runRollover(today: PeriodKey) async throws -> [Goal] {
        runs += 1
        return try await DefaultRolloverService(store: store).runRollover(today: today)
    }
    func apply(_ choice: RolloverChoice, to goalID: UUID, today: PeriodKey) async throws {
        try await DefaultRolloverService(store: store).apply(choice, to: goalID, today: today)
    }
    func applyReview(_ choices: [UUID: RolloverChoice], today: PeriodKey) async throws {
        try await DefaultRolloverService(store: store).applyReview(choices, today: today)
    }
}
