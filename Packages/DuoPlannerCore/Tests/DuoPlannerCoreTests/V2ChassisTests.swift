import Foundation
import Testing
@testable import DuoPlannerCore

private func key(_ raw: String) throws -> PeriodKey {
    try #require(PeriodKey(rawValue: raw))
}

private func goal(
    _ title: String,
    _ raw: String,
    parent: UUID? = nil,
    status: GoalStatus = .toDo,
    domain: LifeDomain? = nil,
    description: String? = nil,
    motivation: String? = nil,
    tags: [String] = []
) throws -> Goal {
    Goal(
        title: title, periodKey: try key(raw), parentID: parent, status: status,
        goalDescription: description, motivation: motivation, domain: domain, tags: tags
    )
}

@Test func dayToDaySamePeriodIsAcceptedAndCrossDayOrNonDayAreRejected() throws {
    let parent = try goal("Parent", "2026-04-03")
    let sameDay = try goal("Same", "2026-04-03", parent: parent.id)
    let otherDay = try goal("Other", "2026-04-04", parent: parent.id)
    try GoalCascade.validate(sameDay, in: [parent, sameDay])

    #expect(throws: GoalCascadeError.periodNotContained) {
        try GoalCascade.validate(otherDay, in: [parent, otherDay])
    }
    #expect(throws: GoalCascadeError.invalidLevel) {
        try GoalCascade.validate(try goal("Week", "2026-W14", parent: parent.id), in: [parent])
    }
}

@Test func rolledOverDayGoalsKeepParentContainmentViaOriginPeriod() throws {
    let week = try goal("Week", "2026-W14")
    var sunday = try goal("Sunday", "2026-04-06", parent: week.id, status: .doing)
    sunday.rolledOverFromPeriodKey = try key("2026-04-05")
    try GoalCascade.validate(sunday, in: [week, sunday])

    let doneParent = try goal("Done parent", "2026-04-03", status: .done)
    var doingChild = try goal("Doing child", "2026-04-04", parent: doneParent.id, status: .doing)
    doingChild.rolledOverFromPeriodKey = try key("2026-04-03")
    try GoalCascade.validate(doingChild, in: [doneParent, doingChild])

    let unrelated = try goal("Other week", "2026-W13")
    var stray = sunday
    stray.parentID = unrelated.id
    #expect(throws: GoalCascadeError.periodNotContained) {
        try GoalCascade.validate(stray, in: [unrelated, stray])
    }
}

@Test func resolvedDomainWalksToRootAndIgnoresDescendantCopies() throws {
    var life = try goal("Life", "life", domain: .health)
    let year = try goal("Year", "2026", parent: life.id, domain: .career)
    let day = try goal("Day", "2026-04-03", parent: year.id)
    let goals = [life, year, day]
    #expect(GoalCascade.resolvedDomain(of: day.id, in: goals) == .health)
    #expect(GoalCascade.resolvedDomain(of: year.id, in: goals) == .health)
    #expect(GoalCascade.resolvedDomain(of: life.id, in: goals) == .health)
    life.domain = .family
    #expect(GoalCascade.resolvedDomain(of: day.id, in: [life, year, day]) == .family)
}

@Test func childDefaultsCopyDescriptionMotivationAndTagsButNeverDomain() throws {
    let parent = try goal("Parent", "2026", domain: .health, description: "SMART", motivation: "Why", tags: ["a"])
    var child = try goal("Child", "2026-Q2", parent: parent.id, domain: .career)
    child = GoalCascade.applyingChildDefaults(child, from: parent)
    #expect(child.goalDescription == "SMART")
    #expect(child.motivation == "Why")
    #expect(child.tags == ["a"])
    #expect(child.domain == nil)

    var kept = try goal("Kept", "2026-Q2", parent: parent.id, description: "Own", motivation: "Mine", tags: ["z"])
    kept = GoalCascade.applyingChildDefaults(kept, from: parent)
    #expect(kept.goalDescription == "Own")
    #expect(kept.motivation == "Mine")
    #expect(kept.tags == ["z"])
}

@Test func subtreeAndDescendantCountIncludeNestedDayGoals() throws {
    let week = try goal("Week", "2026-W14")
    let day = try goal("Day", "2026-04-03", parent: week.id)
    let sub = try goal("Sub", "2026-04-03", parent: day.id)
    let goals = [week, day, sub]
    #expect(GoalCascade.descendantCount(of: week.id, in: goals) == 2)
    #expect(GoalCascade.subtree(of: week.id, in: goals).map(\.title) == ["Week", "Day", "Sub"])
    #expect(GoalCascade.descendantCount(of: sub.id, in: goals) == 0)
}

@Test func rollupCountsDoneOverActiveAndExcludesCancelled() throws {
    let week = try goal("Week", "2026-W14")
    let done = try goal("Done", "2026-04-03", parent: week.id, status: .done)
    let doing = try goal("Doing", "2026-04-04", parent: week.id, status: .doing)
    let cancelled = try goal("Gone", "2026-04-05", parent: week.id, status: .cancelled)
    #expect(GoalCascade.progress(for: week.id, in: [week, done, doing, cancelled]) == 0.5)

    let leafDone = try goal("Leaf", "2026-04-03", status: .done)
    let leafOpen = try goal("Open", "2026-04-04", status: .doing)
    #expect(ProgressRollupCalculator.progress(for: leafDone.id, in: [leafDone]) == 1)
    #expect(ProgressRollupCalculator.progress(for: leafOpen.id, in: [leafOpen]) == 0)

    let parent = try goal("Parent", "2026-05", status: .done)
    let onlyCancelled = try goal("Gone", "2026-05-01", parent: parent.id, status: .cancelled)
    #expect(ProgressRollupCalculator.progress(for: parent.id, in: [parent, onlyCancelled]) == 1)
}

@Test func parentDonePromptRequiresAllActiveDescendantsDone() throws {
    let parent = try goal("Parent", "2026-W14")
    let done = try goal("Done", "2026-04-03", parent: parent.id, status: .done)
    let open = try goal("Open", "2026-04-04", parent: parent.id, status: .doing)
    let cancelled = try goal("Gone", "2026-04-05", parent: parent.id, status: .cancelled)
    #expect(!ProgressRollupCalculator.shouldPromptParentDone(for: parent.id, in: [parent, done, open, cancelled]))
    #expect(ProgressRollupCalculator.shouldPromptParentDone(for: parent.id, in: [parent, done, cancelled]))

    var finished = parent
    finished.status = .done
    #expect(!ProgressRollupCalculator.shouldPromptParentDone(for: finished.id, in: [finished, done]))
}

@Test func rolloverMovesPastDueUnfinishedDayGoalsOnceAndPreservesOrigin() throws {
    let today = try key("2026-04-04")
    let past = try goal("Past", "2026-04-03", status: .doing)
    let done = try goal("Done", "2026-04-03", status: .done)
    let cancelled = try goal("Gone", "2026-04-02", status: .cancelled)
    let current = try goal("Today", "2026-04-04")
    let week = try goal("Week", "2026-W14")
    let catalog = [past, done, cancelled, current, week]

    let moved = RolloverPlanner.plan(goals: catalog, today: today)
    #expect(moved.map(\.id) == [past.id])
    #expect(moved[0].periodKey == today)
    #expect(moved[0].rolledOverFromPeriodKey?.rawValue == "2026-04-03")
    #expect(moved[0].id == past.id)

    var catalogAfter = catalog
    catalogAfter[0] = moved[0]
    #expect(RolloverPlanner.plan(goals: catalogAfter, today: today).isEmpty)

    var already = past
    already.rolledOverFromPeriodKey = try key("2026-04-01")
    already.periodKey = try key("2026-04-03")
    let again = RolloverPlanner.moved(already, to: today)
    #expect(again.rolledOverFromPeriodKey?.rawValue == "2026-04-01")
}

@Test func rolloverIgnoresNonDayTodayKeys() throws {
    let past = try goal("Past", "2026-04-03", status: .doing)
    let catalog = [past]
    for raw in ["2026-W14", "life", "2026", "2026-Q2", "2026-04"] {
        let today = try key(raw)
        #expect(RolloverPlanner.candidates(in: catalog, today: today).isEmpty)
        #expect(RolloverPlanner.plan(goals: catalog, today: today).isEmpty)
    }
}

@Test func rolloverApplyKeepTodayTomorrowAndCancel() throws {
    let today = try key("2026-04-04")
    let past = try goal("Past", "2026-04-03", status: .doing)

    let kept = RolloverPlanner.apply(.keepToday, to: past, today: today)
    #expect(kept.periodKey == today)
    #expect(kept.rolledOverFromPeriodKey?.rawValue == "2026-04-03")
    #expect(kept.status == .doing)

    let tomorrow = RolloverPlanner.apply(.tomorrow, to: past, today: today)
    #expect(tomorrow.periodKey.rawValue == "2026-04-05")
    #expect(tomorrow.rolledOverFromPeriodKey?.rawValue == "2026-04-03")

    let cancelled = RolloverPlanner.apply(.cancel, to: past, today: today)
    #expect(cancelled.status == .cancelled)
    #expect(cancelled.periodKey.rawValue == "2026-04-03")
    #expect(cancelled.id == past.id)
}

@Test func deleteSubtreeRemovesDescendantsBeforeTheRoot() async throws {
    let repo = MemoryGoalRepository()
    let week = try goal("Week", "2026-W14")
    let day = try goal("Day", "2026-04-03", parent: week.id)
    let sub = try goal("Sub", "2026-04-03", parent: day.id)
    try await repo.save(week)
    try await repo.save(day)
    try await repo.save(sub)

    try await repo.deleteSubtree(id: week.id)
    #expect(await repo.deletionOrder() == [sub.id, day.id, week.id])
    #expect(try await repo.allGoals().isEmpty)
}

@Test func goalFilterMatchesResolvedDomainStatusAndSearch() async throws {
    let repo = MemoryGoalRepository()
    let life = try goal("Life", "life", domain: .health)
    let year = try goal("Year ship", "2026", parent: life.id, status: .doing, tags: ["focus"])
    try await repo.save(life)
    try await repo.save(year)
    let matched = try await repo.goals(matching: GoalFilter(domain: .health, status: .doing, query: "ship"))
    #expect(matched.map(\.title) == ["Year ship"])
}

private actor MemoryGoalRepository: GoalRepository {
    private var stored: [UUID: Goal] = [:]
    private var deletedIDs: [UUID] = []
    func goals(for periodKey: PeriodKey) async throws -> [Goal] { stored.values.filter { $0.periodKey == periodKey } }
    func allGoals() async throws -> [Goal] { Array(stored.values) }
    func goal(id: UUID) async throws -> Goal? { stored[id] }
    func descendants(of id: UUID) async throws -> [Goal] { GoalCascade.descendants(of: id, in: Array(stored.values)) }
    func ancestors(of id: UUID) async throws -> [Goal] { GoalCascade.ancestors(of: id, in: Array(stored.values)) }
    func save(_ goal: Goal) async throws { stored[goal.id] = goal }
    func saveAll(_ goals: [Goal]) async throws { for goal in goals { stored[goal.id] = goal } }
    func delete(id: UUID) async throws {
        deletedIDs.append(id)
        stored.removeValue(forKey: id)
    }
    func deletionOrder() -> [UUID] { deletedIDs }
}
