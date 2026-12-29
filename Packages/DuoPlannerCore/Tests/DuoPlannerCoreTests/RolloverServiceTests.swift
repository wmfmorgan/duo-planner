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

@Test func validateSaveAllowsDoneAfterRolloverParentChildSplit() throws {
    let day1 = try #require(PeriodKey(rawValue: "2026-04-01"))
    let day2 = try #require(PeriodKey(rawValue: "2026-04-02"))
    let day3 = try #require(PeriodKey(rawValue: "2026-04-03"))
    let parent = Goal(title: "Parent", periodKey: day1, status: .doing)
    let child = Goal(title: "Child", periodKey: day1, parentID: parent.id, status: .doing)
    var goals = [parent, child]
    replaceAll(RolloverPlanner.movedWithDayDescendants(parent, to: day2, in: goals), in: &goals)
    let storedParent = try #require(goals.first { $0.id == parent.id })
    let storedChild = try #require(goals.first { $0.id == child.id })

    var doneParent = storedParent
    doneParent.status = .done
    replace(doneParent, in: &goals)
    try GoalCascade.validateSave(doneParent, replacing: storedParent, in: goals)

    replaceAll(RolloverPlanner.moves(for: .tomorrow, goal: storedChild, today: day2, in: goals), in: &goals)
    let splitChild = try #require(goals.first { $0.id == child.id })
    #expect(splitChild.periodKey == day3)
    #expect(throws: GoalCascadeError.periodNotContained) {
        try GoalCascade.validate(splitChild, in: goals)
    }
    var doneChild = splitChild
    doneChild.status = .done
    replace(doneChild, in: &goals)
    try GoalCascade.validateSave(doneChild, replacing: splitChild, in: goals)

    var doneParentAgain = doneParent
    doneParentAgain.reflection = "Finished"
    replace(doneParentAgain, in: &goals)
    try GoalCascade.validateSave(doneParentAgain, replacing: doneParent, in: goals)
}

@Test func validateSaveAllowsDoneAfterReviewApplyParentChildSplit() async throws {
    let today = try #require(PeriodKey(rawValue: "2026-04-04"))
    var parent = Goal(title: "Parent", periodKey: today, status: .doing)
    parent.rolloverReviewDay = today
    var child = Goal(title: "Child", periodKey: today, parentID: parent.id, status: .doing)
    child.rolloverReviewDay = today
    let store = MemoryRolloverStore(goals: [parent, child])
    let service = DefaultRolloverService(store: store)
    try await service.applyReview(
        [parent.id: .tomorrow, child.id: .keepToday],
        today: today
    )
    let goals = try await store.allGoals()
    let storedParent = try #require(goals.first { $0.id == parent.id })
    let storedChild = try #require(goals.first { $0.id == child.id })
    #expect(storedParent.periodKey.rawValue == "2026-04-05")
    #expect(storedChild.periodKey == today)
    #expect(storedChild.parentID == parent.id)
    var doneChild = storedChild
    doneChild.status = .done
    try GoalCascade.validateSave(doneChild, replacing: storedChild, in: goals)
    var doneParent = storedParent
    doneParent.status = .done
    try GoalCascade.validateSave(doneParent, replacing: storedParent, in: goals)
}

@Test func validateSaveAllowsDoneWhenParentMovesAheadOfChild() throws {
    let yesterday = try #require(PeriodKey(rawValue: "2026-04-02"))
    let today = try #require(PeriodKey(rawValue: "2026-04-03"))
    let tomorrow = try #require(PeriodKey(rawValue: "2026-04-04"))
    let parent = Goal(title: "Parent", periodKey: yesterday, status: .doing)
    let child = Goal(title: "Child", periodKey: yesterday, parentID: parent.id, status: .doing)
    var goals = [parent, child]
    replaceAll(RolloverPlanner.movedWithDayDescendants(parent, to: today, in: goals), in: &goals)
    let onTodayParent = try #require(goals.first { $0.id == parent.id })
    let onTodayChild = try #require(goals.first { $0.id == child.id })
    let parentAhead = RolloverPlanner.moved(onTodayParent, to: tomorrow)
    replace(parentAhead, in: &goals)
    #expect(throws: GoalCascadeError.periodNotContained) {
        try GoalCascade.validate(onTodayChild, in: goals)
    }
    var doneParent = parentAhead
    doneParent.status = .done
    replace(doneParent, in: &goals)
    try GoalCascade.validateSave(doneParent, replacing: parentAhead, in: goals)
    var doneChild = onTodayChild
    doneChild.status = .done
    replace(doneChild, in: &goals)
    try GoalCascade.validateSave(doneChild, replacing: onTodayChild, in: goals)
}

@Test func validateSaveAllowsDoneAfterDayRolledPastWeekParent() throws {
    let dayInW16 = try #require(PeriodKey(rawValue: "2026-04-13"))
    let dayInW17 = try #require(PeriodKey(rawValue: "2026-04-20"))
    let dayInW18 = try #require(PeriodKey(rawValue: "2026-04-27"))
    let weekW17Key = try #require(PeriodKey(rawValue: "2026-W17"))
    let week = Goal(title: "Week", periodKey: weekW17Key, status: .doing)
    let day = Goal(title: "Day", periodKey: dayInW16, status: .doing)
    let moved = RolloverPlanner.moved(day, to: dayInW17)
    var linked = moved
    linked.parentID = week.id
    var goals = [week, linked]
    try GoalCascade.validateSave(linked, replacing: moved, in: goals)
    let rolledPast = RolloverPlanner.moved(linked, to: dayInW18)
    replace(rolledPast, in: &goals)
    #expect(throws: GoalCascadeError.periodNotContained) {
        try GoalCascade.validate(rolledPast, in: goals)
    }
    var doneWeek = week
    doneWeek.status = .done
    replace(doneWeek, in: &goals)
    try GoalCascade.validateSave(doneWeek, replacing: week, in: goals)
    var doneDay = rolledPast
    doneDay.status = .done
    replace(doneDay, in: &goals)
    try GoalCascade.validateSave(doneDay, replacing: rolledPast, in: goals)
}

@Test func validateSaveStillRejectsInvalidPeriodAndStructureEdits() throws {
    let year = Goal(title: "Year", periodKey: try #require(PeriodKey(rawValue: "2026")))
    let mismatchKey = try #require(PeriodKey(rawValue: "2025-Q1"))
    let newborn = Goal(
        title: "Bad",
        periodKey: mismatchKey,
        parentID: year.id
    )
    #expect(throws: GoalCascadeError.periodNotContained) {
        try GoalCascade.validateSave(newborn, replacing: nil, in: [year, newborn])
    }

    let quarter = Goal(
        title: "Quarter",
        periodKey: try #require(PeriodKey(rawValue: "2026-Q2")),
        parentID: year.id
    )
    let otherYear = Goal(title: "Other", periodKey: try #require(PeriodKey(rawValue: "2025")))
    var relinked = quarter
    relinked.parentID = otherYear.id
    #expect(throws: GoalCascadeError.periodNotContained) {
        try GoalCascade.validateSave(relinked, replacing: quarter, in: [year, otherYear, relinked])
    }

    var periodEdited = quarter
    periodEdited.periodKey = try #require(PeriodKey(rawValue: "2025-Q1"))
    #expect(throws: GoalCascadeError.periodNotContained) {
        try GoalCascade.validateSave(periodEdited, replacing: quarter, in: [year, periodEdited])
    }

    var refitQuarter = quarter
    refitQuarter.periodKey = try #require(PeriodKey(rawValue: "2026-Q3"))
    try GoalCascade.validateSave(refitQuarter, replacing: quarter, in: [year, refitQuarter])

    let child = Goal(
        title: "Day",
        periodKey: try #require(PeriodKey(rawValue: "2026-04-03")),
        parentID: year.id
    )
    var shrunkParent = year
    shrunkParent.periodKey = try #require(PeriodKey(rawValue: "2025"))
    let shrunkGoals = [shrunkParent, child]
    #expect(throws: GoalCascadeError.periodNotContained) {
        try GoalCascade.validateSave(shrunkParent, replacing: year, in: shrunkGoals)
    }

    var cycleYear = year
    cycleYear.parentID = quarter.id
    #expect(throws: GoalCascadeError.cycle) {
        try GoalCascade.validateSave(cycleYear, replacing: year, in: [cycleYear, quarter])
    }

    var selfParent = year
    selfParent.parentID = year.id
    #expect(throws: GoalCascadeError.selfParent) {
        try GoalCascade.validateSave(selfParent.updating(status: .done), replacing: year, in: [selfParent])
    }

    var orphan = quarter
    orphan.parentID = UUID()
    #expect(throws: GoalCascadeError.parentNotFound) {
        try GoalCascade.validateSave(orphan.updating(status: .done), replacing: quarter, in: [orphan])
    }

    let dayParent = Goal(title: "Day", periodKey: try #require(PeriodKey(rawValue: "2026-04-03")))
    let weekChild = Goal(
        title: "Week",
        periodKey: try #require(PeriodKey(rawValue: "2026-W14")),
        parentID: dayParent.id
    )
    #expect(throws: GoalCascadeError.invalidLevel) {
        try GoalCascade.validateSave(
            weekChild.updating(status: .done), replacing: weekChild, in: [dayParent, weekChild]
        )
    }
}

@Test func validateSaveReportsInvalidLevelWhenYearParentBecomesDayWithQuarterChild() throws {
    let year = Goal(title: "Year", periodKey: try #require(PeriodKey(rawValue: "2026")))
    let quarter = Goal(
        title: "Quarter",
        periodKey: try #require(PeriodKey(rawValue: "2026-Q2")),
        parentID: year.id
    )
    var dayParent = year
    dayParent.level = .day
    dayParent.periodKey = try #require(PeriodKey(rawValue: "2026-04-03"))
    #expect(throws: GoalCascadeError.invalidLevel) {
        try GoalCascade.validateSave(dayParent, replacing: year, in: [dayParent, quarter])
    }
}

private func replace(_ goal: Goal, in goals: inout [Goal]) {
    if let index = goals.firstIndex(where: { $0.id == goal.id }) {
        goals[index] = goal
    }
}

private func replaceAll(_ moves: [Goal], in goals: inout [Goal]) {
    for move in moves { replace(move, in: &goals) }
}

private extension Goal {
    func updating(status: GoalStatus) -> Goal {
        var next = self
        next.status = status
        return next
    }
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
