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

@Test func stepPeriodRespectsParentBounds() throws {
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
}

@Test @MainActor func sessionTreeAddCreatesRootAndChildGoals() async throws {
    let today = try key("2027-03-10")
    let repo = InMemoryGoalRepository()
    let session = SpreadSession(repository: repo, calendar: StubCalendarProvider())
    await session.load(period: today)

    let created = await session.addTreeGoal(title: "  Root Day  ", periodKey: today, refreshPeriod: today)
    let parent = try #require(created)
    #expect(parent.title == "Root Day")
    #expect(session.catalog.contains(where: { $0.id == parent.id }))

    let child = try #require(await session.addTreeGoal(title: "Same Day Kid", periodKey: today, parentID: parent.id, refreshPeriod: today))
    #expect(child.parentID == parent.id)
    #expect(session.catalog.contains(where: { $0.id == child.id }))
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
