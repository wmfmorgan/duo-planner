import Foundation
import Testing
@testable import DuoPlannerCore

private func key(_ raw: String) throws -> PeriodKey {
    try #require(PeriodKey(rawValue: raw))
}

@Test func rootDefaultsMapAllToDayTodayAndEachLevelToCurrentPeriod() throws {
    let today = try key("2027-01-01")
    #expect(GoalEditing.rootDefaults(selectedPill: nil, today: today) == (.day, today))
    #expect(GoalEditing.rootDefaults(selectedPill: .life, today: today) == (.life, .life))
    #expect(GoalEditing.rootDefaults(selectedPill: .year, today: today) == (.year, try key("2027")))
    #expect(GoalEditing.rootDefaults(selectedPill: .quarter, today: today) == (.quarter, try key("2027-Q1")))
    #expect(GoalEditing.rootDefaults(selectedPill: .month, today: today) == (.month, try key("2027-01")))
    #expect(GoalEditing.rootDefaults(selectedPill: .week, today: today) == (.week, try key("2026-W53")))
    #expect(GoalEditing.rootDefaults(selectedPill: .day, today: today) == (.day, today))
}

@Test func childDefaultsUseTodayWhenInRangeAndFirstPeriodWhenOutOfRangeAndDayTakesParentDay() throws {
    let today = try key("2026-04-15")
    let life = Goal(title: "Life", periodKey: .life)
    #expect(GoalEditing.childDefaults(under: life, today: today) == (.year, try key("2026")))

    let thisYear = Goal(title: "2026", periodKey: try key("2026"))
    #expect(GoalEditing.childDefaults(under: thisYear, today: today) == (.quarter, try key("2026-Q2")))

    let futureYear = Goal(title: "2028", periodKey: try key("2028"))
    #expect(GoalEditing.childDefaults(under: futureYear, today: today) == (.quarter, try key("2028-Q1")))

    let q4 = Goal(title: "Q4", periodKey: try key("2026-Q4"))
    #expect(GoalEditing.childDefaults(under: q4, today: today) == (.month, try key("2026-10")))

    let dec = Goal(title: "Dec", periodKey: try key("2026-12"))
    #expect(GoalEditing.childDefaults(under: dec, today: today) == (.week, try key("2026-W49")))

    let futureWeek = Goal(title: "W20", periodKey: try key("2026-W20"))
    #expect(GoalEditing.childDefaults(under: futureWeek, today: today) == (.day, try key("2026-05-11")))

    let otherDay = Goal(title: "Other Day", periodKey: try key("2026-06-01"))
    #expect(GoalEditing.childDefaults(under: otherDay, today: today) == (.day, try key("2026-06-01")))
}

@Test func boundaryPeriodHandlesIsoWeekYearCrossingsAndLeapFebruary() throws {
    // 2027-01-01 is a Friday in 2026-W53, so the first ISO week whose Thursday is in 2027 is 2027-W01.
    #expect(GoalEditing.firstPeriod(of: .week, inside: try key("2027")) == (try key("2027-W01")))
    #expect(GoalEditing.firstPeriod(of: .week, inside: try key("2027-01")) == (try key("2027-W01")))
    #expect(GoalEditing.lastPeriod(of: .week, inside: try key("2026")) == (try key("2026-W53")))
    #expect(GoalEditing.lastPeriod(of: .week, inside: try key("2026-12")) == (try key("2026-W53")))
    #expect(GoalEditing.firstPeriod(of: .week, inside: try key("2026")) == (try key("2026-W01")))
    #expect(GoalEditing.firstPeriod(of: .week, inside: try key("2021")) == (try key("2021-W01")))
    #expect(GoalEditing.lastPeriod(of: .week, inside: try key("2020")) == (try key("2020-W53")))

    // Leap-year February, non-leap February, century rules, and month-ends falling in the next month's ISO week.
    #expect(GoalEditing.lastPeriod(of: .day, inside: try key("2024-02")) == (try key("2024-02-29")))
    #expect(GoalEditing.lastPeriod(of: .day, inside: try key("2026-02")) == (try key("2026-02-28")))
    #expect(GoalEditing.lastPeriod(of: .day, inside: try key("2000-02")) == (try key("2000-02-29")))
    #expect(GoalEditing.lastPeriod(of: .day, inside: try key("2100-02")) == (try key("2100-02-28")))
    #expect(GoalEditing.lastPeriod(of: .day, inside: try key("2026-03")) == (try key("2026-03-31")))
    #expect(GoalEditing.firstPeriod(of: .day, inside: try key("2027-01")) == (try key("2027-01-01")))
}

@Test func stepPeriodAndDateSpanAndDayRangeRespectParentBounds() throws {
    let locale = Locale(identifier: "en_US")
    let gmt = TimeZone(secondsFromGMT: 0)!
    let year2027 = try key("2027")
    let q1 = try key("2027-Q1")
    let q4 = try key("2027-Q4")
    #expect(GoalEditing.stepPeriod(q1, delta: 1, within: year2027) == (try key("2027-Q2")))
    #expect(GoalEditing.stepPeriod(q1, delta: -1, within: year2027) == nil)
    #expect(GoalEditing.stepPeriod(q4, delta: 1, within: year2027) == nil)
    #expect(GoalEditing.stepPeriod(q4, delta: 1, within: nil) == (try key("2028-Q1")))
    #expect(GoalEditing.stepPeriod(try key("2026-12"), delta: 1, within: nil) == (try key("2027-01")))
    #expect(GoalEditing.stepPeriod(try key("2026-W53"), delta: 1, within: nil) == (try key("2027-W01")))
    #expect(GoalEditing.stepPeriod(.life, delta: 1, within: nil) == nil)
    #expect(GoalEditing.stepPeriod(try key("2027-01-01"), delta: 1, within: nil) == nil)

    #expect(GoalEditing.dateSpan(for: q1, locale: locale, timeZone: gmt) == "Jan 1 – Mar 31, 2027")
    #expect(GoalEditing.dateSpan(for: try key("2026-W53"), locale: locale, timeZone: gmt) == "Dec 28, 2026 – Jan 3, 2027")
    #expect(GoalEditing.dateSpan(for: .life, locale: locale, timeZone: gmt) == nil)
    #expect(GoalEditing.dateSpan(for: try key("2027-01-01"), locale: locale, timeZone: gmt) == nil)
    #expect(GoalEditing.periodMovedNote(q1) == "Period moves to Q1 2027 to fit the new parent.")

    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = gmt
    #expect(GoalEditing.dayRange(within: nil, calendar: cal) == nil)
    #expect(GoalEditing.dayRange(within: .life, calendar: cal) == nil)
    let q1Range = try #require(GoalEditing.dayRange(within: q1, calendar: cal))
    #expect(PeriodKey.day(containing: q1Range.lowerBound, timeZone: gmt) == (try key("2027-01-01")))
    #expect(PeriodKey.day(containing: q1Range.upperBound, timeZone: gmt) == (try key("2027-03-31")))
}

@Test func levelRestrictionAndRetargetAndIncompatibleChildrenFollowSpec() throws {
    let today = try key("2027-03-10")
    let year = Goal(title: "2027", periodKey: try key("2027"))
    let week = Goal(title: "W10", periodKey: try key("2027-W10"))
    let day = Goal(title: "Day", periodKey: today)

    #expect(GoalEditing.isLevelAllowed(.life, parent: nil))
    #expect(!GoalEditing.isLevelAllowed(.year, parent: year))
    #expect(GoalEditing.isLevelAllowed(.quarter, parent: year))
    #expect(GoalEditing.isLevelAllowed(.day, parent: day))
    #expect(!GoalEditing.isLevelAllowed(.week, parent: day))
    #expect(GoalEditing.levelRestrictionNote(for: nil) == nil)
    #expect(GoalEditing.levelRestrictionNote(for: year) == "Its parent is a Year goal, so it must be Quarter or lower.")
    #expect(GoalEditing.levelRestrictionNote(for: week) == "Its parent is a Week goal, so it must be a Day goal.")
    #expect(GoalEditing.levelRestrictionNote(for: day) == "Its parent is a Day goal, so it must be a Day goal.")

    #expect(GoalEditing.retargetPeriod(from: .life, to: .month, parent: nil, today: today) == (try key("2027-03")))
    #expect(GoalEditing.retargetPeriod(from: try key("2026-06"), to: .quarter, parent: year, today: today) == (try key("2027-Q1")))
    #expect(GoalEditing.retargetPeriod(from: try key("2027-01-01"), to: .day, parent: day, today: today) == today)

    let q1 = Goal(title: "Q1", periodKey: try key("2027-Q1"), parentID: year.id)
    let badChild = Goal(title: "Mar", periodKey: try key("2027-03"), parentID: q1.id)
    let bad = GoalEditing.incompatibleChildren(of: q1, newLevel: .month, newPeriod: try key("2027-01"), in: [year, q1, badChild])
    #expect(bad.map(\.id) == [badChild.id])
    #expect(GoalEditing.incompatibleChildrenNote(level: .month, count: 1) == "Can't change to Month: 1 sub-goal wouldn't fit.")
    #expect(GoalEditing.incompatibleChildrenNote(level: .month, count: 2) == "Can't change to Month: 2 sub-goals wouldn't fit.")
}

@Test func validParentsEnforceCascadeDepthSixAndOrderingAndReparentClamping() throws {
    let day = try key("2027-03-10")
    let d0 = Goal(title: "L0", periodKey: .life)
    let d1 = Goal(title: "L1", periodKey: try key("2027"), parentID: d0.id)
    let d2 = Goal(title: "L2", periodKey: try key("2027-Q1"), parentID: d1.id)
    let d3 = Goal(title: "L3", periodKey: try key("2027-03"), parentID: d2.id)
    let d4 = Goal(title: "L4", periodKey: try key("2027-W10"), parentID: d3.id)
    let d5 = Goal(title: "L5", periodKey: day, parentID: d4.id)
    let d6 = Goal(title: "L6", periodKey: day, parentID: d5.id)
    let cancelled = Goal(title: "Cancelled Year", periodKey: try key("2027"), status: .cancelled)
    let candidate = Goal(title: "Loose Day", periodKey: day)
    let all = [d0, d1, d2, d3, d4, d5, d6, cancelled, candidate]

    let parents = GoalEditing.validParents(for: candidate, level: .day, period: day, in: all)
    #expect(parents.map(\.title) == ["L0", "L1", "L2", "L3", "L4", "L5"])
    #expect(!parents.contains(where: { $0.id == d6.id }))
    #expect(!parents.contains(where: { $0.id == cancelled.id }))

    let childUnderCandidate = Goal(title: "Kid", periodKey: day, parentID: candidate.id)
    let parentsWithSubtree = GoalEditing.validParents(for: candidate, level: .day, period: day, in: all + [childUnderCandidate])
    #expect(!parentsWithSubtree.contains(where: { $0.id == d5.id }))
    #expect(parentsWithSubtree.contains(where: { $0.id == d4.id }))

    let otherYear = Goal(title: "2028", periodKey: try key("2028"))
    let clamped = GoalEditing.reparentPeriod(try key("2027-03"), into: otherYear)
    #expect(clamped.period == (try key("2028-01")))
    #expect(clamped.moved)
}

@Test func redatingDayParentMovesSameDayDoneAndCancelledSubGoalsAtomically() throws {
    let day1 = try key("2027-03-10")
    let day2 = try key("2027-03-15")
    let parent = Goal(title: "Day Parent", periodKey: day1, status: .doing, domain: .health)
    let childDone = Goal(title: "Done Child", periodKey: day1, parentID: parent.id, status: .done)
    let childCancelled = Goal(title: "Cancelled Child", periodKey: day1, parentID: parent.id, status: .cancelled)
    let grandchild = Goal(title: "Grandchild", periodKey: day1, parentID: childDone.id, status: .toDo)
    let splitChild = Goal(
        title: "Split Child",
        periodKey: try key("2027-03-11"),
        parentID: parent.id,
        status: .toDo,
        rolledOverFromPeriodKey: day1
    )
    let catalog = [parent, childDone, childCancelled, grandchild, splitChild]

    let sameDay = GoalEditing.sameDaySubGoals(of: parent, in: catalog)
    #expect(Set(sameDay.map(\.id)) == Set([childDone.id, childCancelled.id, grandchild.id]))
    #expect(GoalEditing.sameDayMoveNote(count: 1) == "1 sub-goal on this day will move with it.")
    #expect(GoalEditing.sameDayMoveNote(count: 3) == "3 sub-goals on this day will move with it.")

    let batch = GoalEditing.editedGoals(
        original: parent,
        title: "  Renamed Parent  ",
        level: .day,
        period: day2,
        parentID: nil,
        in: catalog
    )
    #expect(batch.count == 4)
    #expect(batch[0].title == "Renamed Parent")
    #expect(batch.allSatisfy { $0.periodKey == day2 })
    #expect(!batch.contains(where: { $0.id == splitChild.id }))
}

@Test @MainActor func sessionTreeAddAndSaveEditedGoals() async throws {
    let today = try key("2027-03-10")
    let day2 = try key("2027-03-12")
    let repo = InMemoryGoalRepository()
    let session = SpreadSession(repository: repo, calendar: StubCalendarProvider())
    await session.load(period: today)

    let created = await session.addTreeGoal(title: "  Root Day  ", periodKey: today, refreshPeriod: today)
    let parent = try #require(created)
    #expect(parent.title == "Root Day")
    #expect(session.catalog.contains(where: { $0.id == parent.id }))

    let child = try #require(await session.addTreeGoal(title: "Same Day Kid", periodKey: today, parentID: parent.id, refreshPeriod: today))
    let edits = GoalEditing.editedGoals(
        original: parent,
        title: "Moved Parent",
        level: .day,
        period: day2,
        parentID: nil,
        in: session.catalog
    )
    let saved = await session.saveEditedGoals(edits, refreshPeriod: today)
    #expect(saved)
    #expect(session.goal(id: parent.id)?.periodKey == day2)
    #expect(session.goal(id: child.id)?.periodKey == day2)
}

private actor InMemoryGoalRepository: GoalRepository {
    private var store: [UUID: Goal] = [:]
    func goals(for periodKey: PeriodKey) async throws -> [Goal] { store.values.filter { $0.periodKey == periodKey } }
    func allGoals() async throws -> [Goal] { Array(store.values).sorted(by: GoalCascade.ordered) }
    func goal(id: UUID) async throws -> Goal? { store[id] }
    func descendants(of id: UUID) async throws -> [Goal] { GoalCascade.descendants(of: id, in: Array(store.values)) }
    func ancestors(of id: UUID) async throws -> [Goal] { GoalCascade.ancestors(of: id, in: Array(store.values)) }
    func save(_ goal: Goal) async throws { store[goal.id] = goal }
    func saveAll(_ goals: [Goal]) async throws { for g in goals { store[g.id] = g } }
    func delete(id: UUID) async throws { store.removeValue(forKey: id) }
}

private struct StubCalendarProvider: CalendarEventProvider {
    var authStatus: CalendarAuthStatus { .denied }
    func requestAccess() async -> CalendarAuthStatus { .denied }
    func events(from start: Date, to end: Date) async throws -> [CalendarEventItem] { [] }
}
