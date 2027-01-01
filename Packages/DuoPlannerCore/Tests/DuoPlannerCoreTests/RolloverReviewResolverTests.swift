import Foundation
import Testing
@testable import DuoPlannerCore

@Test func reviewResolverStartsUntouchedGoalsOnKeepToday() throws {
    let today = try day("2026-04-04")
    let parent = pending("Parent", today: today)
    let resolved = RolloverReviewResolver.resolvedChoices(pending: [parent], ownChoices: [:])
    #expect(resolved[parent.id] == .keepToday)
}

@Test func reviewResolverFollowsParentUntilOwnChoice() throws {
    let today = try day("2026-04-04")
    let parent = pending("Parent", today: today)
    let child = pending("Child", today: today, parent: parent.id)
    let grandchild = pending("Grandchild", today: today, parent: child.id)
    let followed = RolloverReviewResolver.resolvedChoices(
        pending: [parent, child, grandchild],
        ownChoices: [parent.id: .tomorrow]
    )
    #expect(followed[parent.id] == .tomorrow)
    #expect(followed[child.id] == .tomorrow)
    #expect(followed[grandchild.id] == .tomorrow)

    let ownWins = RolloverReviewResolver.resolvedChoices(
        pending: [parent, child, grandchild],
        ownChoices: [parent.id: .tomorrow, child.id: .keepToday]
    )
    #expect(ownWins[child.id] == .keepToday)
    #expect(ownWins[grandchild.id] == .keepToday)
}

@Test func reviewResolverDoesNotSpreadCancelAndResumesFollowing() throws {
    let today = try day("2026-04-04")
    let parent = pending("Parent", today: today)
    let child = pending("Child", today: today, parent: parent.id)
    let cancelled = RolloverReviewResolver.resolvedChoices(
        pending: [parent, child],
        ownChoices: [parent.id: .cancel]
    )
    #expect(cancelled[parent.id] == .cancel)
    #expect(cancelled[child.id] == .keepToday)

    let resumed = RolloverReviewResolver.resolvedChoices(
        pending: [parent, child],
        ownChoices: [parent.id: .tomorrow]
    )
    #expect(resumed[child.id] == .tomorrow)
}

@Test func reviewResolverLeavesUnlistedParentChildOnKeepToday() throws {
    let today = try day("2026-04-04")
    let child = pending("Child", today: today, parent: UUID())
    let resolved = RolloverReviewResolver.resolvedChoices(
        pending: [child],
        ownChoices: [:]
    )
    #expect(resolved[child.id] == .keepToday)
}

@Test func applyReviewSavesOnceParentsFirstWithoutCallingMoves() async throws {
    let today = try day("2026-04-04")
    var parent = pending("Parent", today: today, sortOrder: 1)
    var child = pending("Child", today: today, parent: parent.id, sortOrder: 0)
    parent.rolledOverFromPeriodKey = try day("2026-04-03")
    child.rolledOverFromPeriodKey = try day("2026-04-03")
    let store = ReviewMemoryStore(goals: [child, parent])
    let service = DefaultRolloverService(store: store)

    try await service.applyReview(
        [parent.id: .tomorrow, child.id: .keepToday],
        today: today
    )

    #expect(await store.applyCount == 1)
    let order = await store.lastMoveIDs
    #expect(order.first == parent.id)
    #expect(order.last == child.id)
    let storedParent = try await store.goal(id: parent.id)
    let storedChild = try await store.goal(id: child.id)
    #expect(storedParent?.periodKey.rawValue == "2026-04-05")
    #expect(storedChild?.periodKey == today)
    #expect(storedChild?.parentID == parent.id)
    #expect(storedParent?.rolloverReviewDay == nil)
    #expect(storedChild?.rolloverReviewDay == nil)
    #expect(storedParent?.rolledOverFromPeriodKey?.rawValue == "2026-04-03")
}

@Test func applyReviewSkipsStaleIDsWithoutError() async throws {
    let today = try day("2026-04-04")
    let live = pending("Live", today: today)
    var finished = pending("Finished", today: today)
    finished.status = .done
    finished.rolloverReviewDay = today
    var moved = pending("Moved", today: today)
    moved.periodKey = try day("2026-04-05")
    moved.rolloverReviewDay = today
    let deletedID = UUID()
    let store = ReviewMemoryStore(goals: [live, finished, moved])
    let service = DefaultRolloverService(store: store)

    try await service.applyReview(
        [
            live.id: .tomorrow,
            finished.id: .cancel,
            moved.id: .cancel,
            deletedID: .tomorrow,
        ],
        today: today
    )

    let storedLive = try await store.goal(id: live.id)
    let storedFinished = try await store.goal(id: finished.id)
    let storedMoved = try await store.goal(id: moved.id)
    #expect(storedLive?.periodKey.rawValue == "2026-04-05")
    #expect(storedFinished?.status == .done)
    #expect(storedFinished?.periodKey == today)
    #expect(storedMoved?.periodKey.rawValue == "2026-04-05")
    #expect(storedMoved?.status == .doing)
}

@Test func keepAllTodayIsApplyReviewWithKeepTodayOnEveryPendingID() async throws {
    let today = try day("2026-04-04")
    let first = pending("One", today: today, sortOrder: 0)
    let second = pending("Two", today: today, sortOrder: 1)
    let store = ReviewMemoryStore(goals: [first, second])
    let service = DefaultRolloverService(store: store)
    try await service.applyReview(
        [first.id: .keepToday, second.id: .keepToday],
        today: today
    )
    let keptFirst = try await store.goal(id: first.id)
    let keptSecond = try await store.goal(id: second.id)
    #expect(keptFirst?.periodKey == today)
    #expect(keptSecond?.periodKey == today)
    #expect(keptFirst?.status == .doing)
    #expect(keptSecond?.status == .doing)
    #expect(keptFirst?.rolloverReviewDay == nil)
    #expect(keptSecond?.rolloverReviewDay == nil)
}

@Test func applyReviewCancelOnParentDoesNotCancelListedChild() async throws {
    let today = try day("2026-04-04")
    let parent = pending("Parent", today: today)
    let child = pending("Child", today: today, parent: parent.id)
    let store = ReviewMemoryStore(goals: [parent, child])
    let service = DefaultRolloverService(store: store)
    try await service.applyReview([parent.id: .cancel], today: today)
    let storedParent = try await store.goal(id: parent.id)
    let storedChild = try await store.goal(id: child.id)
    #expect(storedParent?.status == .cancelled)
    #expect(storedChild?.status == .doing)
    #expect(storedChild?.periodKey == today)
    #expect(storedChild?.parentID == parent.id)
    #expect(storedChild?.rolloverReviewDay == nil)
}

@Test func applyReviewMovesFollowingChildWithParent() async throws {
    let today = try day("2026-04-04")
    let origin = try day("2026-04-03")
    var parent = pending("Parent", today: today)
    var child = pending("Child", today: today, parent: parent.id)
    parent.rolledOverFromPeriodKey = origin
    child.rolledOverFromPeriodKey = origin
    let store = ReviewMemoryStore(goals: [parent, child])
    let service = DefaultRolloverService(store: store)
    try await service.applyReview([parent.id: .tomorrow], today: today)
    let storedParent = try await store.goal(id: parent.id)
    let storedChild = try await store.goal(id: child.id)
    #expect(storedParent?.periodKey.rawValue == "2026-04-05")
    #expect(storedChild?.periodKey.rawValue == "2026-04-05")
    #expect(storedChild?.parentID == parent.id)
    #expect(storedParent?.rolloverReviewDay == nil)
    #expect(storedChild?.rolloverReviewDay == nil)
    #expect(storedParent?.rolledOverFromPeriodKey == origin)
    #expect(storedChild?.rolledOverFromPeriodKey == origin)
}

@Test func applyReviewCancelParentLeavesFollowingChildOnTodayReviewed() async throws {
    let today = try day("2026-04-04")
    let parent = pending("Parent", today: today)
    let child = pending("Child", today: today, parent: parent.id)
    let store = ReviewMemoryStore(goals: [parent, child])
    let service = DefaultRolloverService(store: store)
    try await service.applyReview([parent.id: .cancel], today: today)
    let storedParent = try await store.goal(id: parent.id)
    let storedChild = try await store.goal(id: child.id)
    #expect(storedParent?.status == .cancelled)
    #expect(storedChild?.periodKey == today)
    #expect(storedChild?.status == .doing)
    #expect(storedChild?.parentID == parent.id)
    #expect(storedChild?.rolloverReviewDay == nil)
}

@Test func applyReviewLeavesUnlistedDescendantsOnTodayAndLinked() async throws {
    let today = try day("2026-04-04")
    let parent = pending("Parent", today: today)
    let doneChild = Goal(
        title: "Done child", periodKey: today, parentID: parent.id, status: .done
    )
    let cancelledChild = Goal(
        title: "Cancelled child", periodKey: today, parentID: parent.id, status: .cancelled
    )
    let openNeverRolled = Goal(
        title: "Open child", periodKey: today, parentID: parent.id, status: .doing
    )
    let store = ReviewMemoryStore(goals: [parent, doneChild, cancelledChild, openNeverRolled])
    let service = DefaultRolloverService(store: store)
    try await service.applyReview([parent.id: .tomorrow], today: today)
    let storedDone = try await store.goal(id: doneChild.id)
    let storedCancelled = try await store.goal(id: cancelledChild.id)
    let storedOpen = try await store.goal(id: openNeverRolled.id)
    #expect(storedDone?.periodKey == today)
    #expect(storedDone?.parentID == parent.id)
    #expect(storedCancelled?.periodKey == today)
    #expect(storedCancelled?.parentID == parent.id)
    #expect(storedOpen?.periodKey == today)
    #expect(storedOpen?.parentID == parent.id)
    #expect(storedOpen?.rolloverReviewDay == nil)
}

@Test func validateSaveAllowsDoneAfterReviewApplySplit() async throws {
    let today = try day("2026-04-04")
    let parent = pending("Parent", today: today)
    let child = pending("Child", today: today, parent: parent.id)
    let store = ReviewMemoryStore(goals: [parent, child])
    let service = DefaultRolloverService(store: store)
    try await service.applyReview(
        [parent.id: .tomorrow, child.id: .keepToday],
        today: today
    )
    var goals = try await store.allGoals()
    let storedParent = try #require(goals.first { $0.id == parent.id })
    let storedChild = try #require(goals.first { $0.id == child.id })
    #expect(storedParent.periodKey.rawValue == "2026-04-05")
    #expect(storedChild.periodKey == today)
    #expect(throws: GoalCascadeError.periodNotContained) {
        try GoalCascade.validate(storedChild, in: goals)
    }
    var doneParent = storedParent
    doneParent.status = .done
    try GoalCascade.validateSave(doneParent, replacing: storedParent, in: goals)
    var doneChild = storedChild
    doneChild.status = .done
    if let index = goals.firstIndex(where: { $0.id == doneParent.id }) {
        goals[index] = doneParent
    }
    try GoalCascade.validateSave(doneChild, replacing: storedChild, in: goals)
}

@MainActor
@Test func spreadSessionApplyReviewReloadsAndDropsPendingCount() async throws {
    let today = try day("2026-04-04")
    let repo = SessionMemoryGoalRepository()
    let goal = pending("Past", today: today)
    try await repo.save(goal)
    let session = SpreadSession(
        repository: repo,
        calendar: StubCalendarEventProvider(status: .denied),
        rollover: DefaultRolloverService(store: SessionMemoryRolloverStore(repo: repo))
    )
    await session.load(period: today)
    #expect(session.pendingReviewCount == 1)
    let applied = await session.applyReview([goal.id: .tomorrow], period: today)
    #expect(applied == true)
    #expect(session.pendingReviewCount == 0)
    #expect(session.goals.isEmpty)
    let stored = try await repo.goal(id: goal.id)
    #expect(stored?.periodKey.rawValue == "2026-04-05")
}

@MainActor
@Test func rolloverFailureRetriesOnNextLoad() async throws {
    let today = try day("2026-04-04")
    let repo = SessionMemoryGoalRepository()
    let past = Goal(
        title: "Past",
        periodKey: try day("2026-04-03"),
        status: .doing
    )
    try await repo.save(past)
    let service = FlakyRolloverService(store: SessionMemoryRolloverStore(repo: repo))
    let session = SpreadSession(
        repository: repo,
        calendar: StubCalendarEventProvider(status: .denied),
        rollover: service
    )
    await session.load(period: today)
    #expect(session.goals.isEmpty)
    await service.allowSuccess()
    await session.load(period: today)
    #expect(session.goals.map(\.id) == [past.id])
    #expect(session.pendingReviewCount == 1)
}

private func day(_ raw: String) throws -> PeriodKey {
    try #require(PeriodKey(rawValue: raw))
}

private func pending(
    _ title: String,
    today: PeriodKey,
    parent: UUID? = nil,
    sortOrder: Int = 0
) -> Goal {
    var goal = Goal(
        title: title,
        periodKey: today,
        parentID: parent,
        status: .doing,
        sortOrder: sortOrder
    )
    goal.rolloverReviewDay = today
    return goal
}

private actor ReviewMemoryStore: RolloverStore {
    private var stored: [UUID: Goal]
    private(set) var applyCount = 0
    private(set) var lastMoveIDs: [UUID] = []

    init(goals: [Goal]) {
        stored = Dictionary(uniqueKeysWithValues: goals.map { ($0.id, $0) })
    }

    func rolloverCandidates(today: PeriodKey) async throws -> [Goal] {
        RolloverPlanner.candidates(in: Array(stored.values), today: today)
    }

    func applyPeriodMoves(_ goals: [Goal]) async throws {
        applyCount += 1
        lastMoveIDs = goals.map(\.id)
        for goal in goals { stored[goal.id] = goal }
    }

    func goal(id: UUID) async throws -> Goal? { stored[id] }
    func allGoals() async throws -> [Goal] { Array(stored.values) }
}

private actor SessionMemoryGoalRepository: GoalRepository {
    private var stored: [UUID: Goal] = [:]
    func goals(for periodKey: PeriodKey) async throws -> [Goal] { stored.values.filter { $0.periodKey == periodKey } }
    func allGoals() async throws -> [Goal] { Array(stored.values) }
    func goal(id: UUID) async throws -> Goal? { stored[id] }
    func descendants(of id: UUID) async throws -> [Goal] { GoalCascade.descendants(of: id, in: Array(stored.values)) }
    func ancestors(of id: UUID) async throws -> [Goal] { GoalCascade.ancestors(of: id, in: Array(stored.values)) }
    func save(_ goal: Goal) async throws { stored[goal.id] = goal }
    func saveAll(_ goals: [Goal]) async throws { for goal in goals { stored[goal.id] = goal } }
    func delete(id: UUID) async throws { stored.removeValue(forKey: id) }
}

private actor SessionMemoryRolloverStore: RolloverStore {
    let repo: SessionMemoryGoalRepository
    init(repo: SessionMemoryGoalRepository) { self.repo = repo }
    func rolloverCandidates(today: PeriodKey) async throws -> [Goal] {
        RolloverPlanner.candidates(in: try await repo.allGoals(), today: today)
    }
    func applyPeriodMoves(_ goals: [Goal]) async throws {
        for goal in goals { try await repo.save(goal) }
    }
    func goal(id: UUID) async throws -> Goal? { try await repo.goal(id: id) }
    func allGoals() async throws -> [Goal] { try await repo.allGoals() }
}

private actor FlakyRolloverService: RolloverService {
    let store: SessionMemoryRolloverStore
    var shouldFail = true
    init(store: SessionMemoryRolloverStore) { self.store = store }
    func allowSuccess() { shouldFail = false }
    func runRollover(today: PeriodKey) async throws -> [Goal] {
        if shouldFail { throw GoalCascadeError.parentNotFound }
        return try await DefaultRolloverService(store: store).runRollover(today: today)
    }
    func apply(_ choice: RolloverChoice, to goalID: UUID, today: PeriodKey) async throws {
        try await DefaultRolloverService(store: store).apply(choice, to: goalID, today: today)
    }
    func applyReview(_ choices: [UUID: RolloverChoice], today: PeriodKey) async throws {
        try await DefaultRolloverService(store: store).applyReview(choices, today: today)
    }
}
