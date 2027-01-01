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
    status: GoalStatus = .active,
    id: UUID = UUID()
) throws -> Goal {
    Goal(id: id, title: title, periodKey: try key(raw), parentID: parent, status: status)
}

@Test func yearChildPeriodsAreFourQuarters() throws {
    let year = try key("2026")
    #expect(year.childPeriods().map(\.rawValue) == ["2026-Q1", "2026-Q2", "2026-Q3", "2026-Q4"])
}

@Test func quarterChildPeriodsAreThreeMonths() throws {
    #expect(try key("2026-Q1").childPeriods().map(\.rawValue) == ["2026-01", "2026-02", "2026-03"])
    #expect(try key("2026-Q2").childPeriods().map(\.rawValue) == ["2026-04", "2026-05", "2026-06"])
    #expect(try key("2026-Q4").childPeriods().map(\.rawValue) == ["2026-10", "2026-11", "2026-12"])
}

@Test func monthChildPeriodsAreConstituentISOWeeks() throws {
    let april = try key("2026-04")
    #expect(april.childPeriods().map(\.rawValue) == ["2026-W14", "2026-W15", "2026-W16", "2026-W17", "2026-W18"])
    let march = try key("2026-03")
    #expect(march.childPeriods().map(\.rawValue) == ["2026-W10", "2026-W11", "2026-W12", "2026-W13"])
    let january = try key("2026-01")
    #expect(january.childPeriods().first?.rawValue == "2026-W01")
}

@Test func lifeChildPeriodsAreActiveYearsFromGoals() throws {
    let goals = [
        try goal("Life", "life"),
        try goal("Y26", "2026"),
        try goal("Archived", "2025", status: .archived),
        try goal("April", "2026-04"),
        try goal("May", "2024-05"),
    ]
    #expect(PeriodKey.life.childPeriods(in: goals).map(\.rawValue) == ["2024", "2026"])
}

@Test func ancestorPeriodKeysWalkFromDayAndWeekToLife() throws {
    let day = try key("2026-04-15")
    #expect(day.ancestorPeriodKeys().map(\.rawValue) == ["2026-W16", "2026-04", "2026-Q2", "2026", "life"])

    let week14 = try key("2026-W14")
    #expect(week14.ancestorPeriodKeys().map(\.rawValue) == ["2026-04", "2026-Q2", "2026", "life"])

    let week01 = try key("2026-W01")
    #expect(week01.parentPeriod?.rawValue == "2026-01")
    #expect(PeriodKey.life.ancestorPeriodKeys().isEmpty)
}

@Test func ancestorPeriodKeysKeepBoundaryDaysInsideEveryAncestor() throws {
    for raw in ["2025-12-29", "2026-03-31"] {
        let day = try key(raw)
        let ancestors = day.ancestorPeriodKeys()
        #expect(!ancestors.isEmpty)
        for ancestor in ancestors {
            #expect(ancestor.contains(day))
        }
    }
    #expect(try key("2025-12-29").ancestorPeriodKeys().map(\.rawValue) == [
        "2026-W01", "2025-12", "2025-Q4", "2025", "life",
    ])
    #expect(try key("2026-03-31").ancestorPeriodKeys().map(\.rawValue) == [
        "2026-W14", "2026-03", "2026-Q1", "2026", "life",
    ])
}

@Test func childPeriodSummariesCountGoalsAndRollUpProgress() throws {
    let week = try goal("Week", "2026-W16")
    let done = try goal("Done", "2026-04-15", parent: week.id, status: .completed)
    let open = try goal("Open", "2026-04-16", parent: week.id)
    let other = try goal("Other week", "2026-W15")
    let catalog = [week, done, open, other]
    let summary = GoalCascade.rollup(for: try key("2026-W16"), in: catalog)
    #expect(summary.goalCount == 1)
    #expect(summary.progress == 0.5)
    #expect(GoalCascade.rollup(for: try key("2026-W15"), in: catalog).progress == 0)
}

@Test func pinnedCascadeGoalsIncludeAncestorsWhosePeriodContainsSpread() throws {
    let life = try goal("Life", "life")
    let year = try goal("Year", "2026")
    let quarter = try goal("Quarter", "2026-Q2")
    let otherQuarter = try goal("Q1", "2026-Q1")
    let month = try goal("Month", "2026-04")
    let archived = try goal("Old", "2026", status: .archived)
    let day = try goal("Day", "2026-04-15")
    let catalog = [life, year, quarter, otherQuarter, month, archived, day]
    let pinned = GoalCascade.pinnedGoals(for: try key("2026-04-15"), in: catalog)
    #expect(pinned.map(\.title) == ["Life", "Year", "Quarter", "Month"])
}

@Test func parentCandidatesAllowSkippedLevelsAndRejectInvalidLinks() throws {
    let year = try goal("Year", "2026")
    let otherYear = try goal("Other", "2025")
    let quarter = try goal("Quarter", "2026-Q2")
    let month = try goal("Month", "2026-04")
    let day = try goal("Day", "2026-04-15")
    let archived = try goal("Archived", "2026", status: .archived)
    let catalog = [year, otherYear, quarter, month, day, archived]

    #expect(GoalCascade.parentCandidates(for: month, in: catalog).map(\.title) == ["Quarter", "Year"])
    #expect(GoalCascade.parentCandidates(for: day, in: catalog).map(\.title).contains("Year"))
    #expect(!GoalCascade.parentCandidates(for: day, in: catalog).map(\.title).contains("Other"))
    #expect(!GoalCascade.parentCandidates(for: year, in: catalog).map(\.title).contains("Month"))
    #expect(!GoalCascade.parentCandidates(for: month, in: catalog).map(\.title).contains("Archived"))

    var dayWithParent = day
    dayWithParent.parentID = otherYear.id
    let mismatchedParentCount = GoalCascade.parentCandidates(for: dayWithParent, in: catalog)
        .filter { $0.id == otherYear.id }
        .count
    #expect(mismatchedParentCount == 1)

    var cancelledParent = quarter
    cancelledParent.status = .cancelled
    var childOfCancelled = day
    childOfCancelled.parentID = quarter.id
    let withCancelled = catalog.map { $0.id == cancelledParent.id ? cancelledParent : $0 }
    let cancelledParentCount = GoalCascade.parentCandidates(for: childOfCancelled, in: withCancelled)
        .filter { $0.id == quarter.id }
        .count
    #expect(cancelledParentCount == 1)
    #expect(
        !GoalCascade.parentCandidates(for: childOfCancelled, in: withCancelled).map(\.title).contains("Other")
    )

    var inverted = year
    inverted.parentID = month.id
    #expect(throws: GoalCascadeError.invalidLevel) {
        try GoalCascade.validate(inverted, in: catalog)
    }
    var mismatched = month
    mismatched.parentID = otherYear.id
    #expect(throws: GoalCascadeError.periodNotContained) {
        try GoalCascade.validate(mismatched, in: catalog)
    }
}

@MainActor
@Test func spreadSessionLoadsHigherLevelSummariesAndCascadePins() async throws {
    let month = try key("2026-04")
    let year = try goal("Year", "2026")
    let quarter = try goal("Quarter", "2026-Q2")
    let monthGoal = try goal("Month", "2026-04")
    let weekGoal = try goal("Week", "2026-W16", status: .completed)
    let repo = MemoryGoalRepository()
    try await repo.save(year)
    try await repo.save(quarter)
    try await repo.save(monthGoal)
    try await repo.save(weekGoal)

    let session = SpreadSession(repository: repo, calendar: StubCalendarEventProvider(status: .denied))
    await session.load(period: month)
    #expect(session.goals.map(\.title) == ["Month"])
    #expect(session.childSummaries.map(\.period.rawValue) == ["2026-W14", "2026-W15", "2026-W16", "2026-W17", "2026-W18"])
    #expect(session.childSummaries.first { $0.period.rawValue == "2026-W16" }?.goalCount == 1)
    #expect(session.cascadeGoals.map(\.title) == ["Year", "Quarter"])

    await session.pin(monthGoal, to: year.id, period: month)
    #expect(session.goals.first?.parentID == year.id)
    #expect(session.lastErrorMessage == nil)

    await session.pin(monthGoal, to: weekGoal.id, period: month)
    #expect(session.lastErrorMessage == SpreadSession.updateGoalLinkErrorMessage)
    #expect(session.goals.first?.parentID == year.id)
}

@MainActor
@Test func spreadSessionLoadsQuarterYearAndLifeSpreads() async throws {
    let repo = MemoryGoalRepository()
    try await repo.save(try goal("Life", "life"))
    try await repo.save(try goal("Year", "2026"))
    try await repo.save(try goal("Quarter", "2026-Q2"))
    try await repo.save(try goal("Month", "2026-04"))
    let session = SpreadSession(repository: repo, calendar: StubCalendarEventProvider(status: .denied))

    await session.load(period: try key("2026-Q2"))
    #expect(session.childSummaries.map(\.period.rawValue) == ["2026-04", "2026-05", "2026-06"])
    #expect(session.cascadeGoals.map(\.title) == ["Life", "Year"])

    await session.load(period: try key("2026"))
    #expect(session.childSummaries.map(\.period.rawValue) == ["2026-Q1", "2026-Q2", "2026-Q3", "2026-Q4"])
    #expect(session.cascadeGoals.map(\.title) == ["Life"])

    await session.load(period: .life)
    #expect(session.goals.map(\.title) == ["Life"])
    #expect(session.childSummaries.map(\.period.rawValue) == ["2026"])
    #expect(session.cascadeGoals.isEmpty)
}

@MainActor
@Test func pinFailurePreservesGoalsAndSetsLastErrorMessage() async throws {
    let month = try key("2026-04")
    let monthGoal = try goal("Month", "2026-04")
    let repo = MemoryGoalRepository()
    try await repo.save(monthGoal)
    let session = SpreadSession(repository: repo, calendar: StubCalendarEventProvider(status: .denied))
    await session.load(period: month)
    await session.pin(monthGoal, to: UUID(), period: month)
    #expect(session.lastErrorMessage == SpreadSession.updateGoalLinkErrorMessage)
    #expect(session.goals.map(\.id) == [monthGoal.id])
    #expect(session.goals.first?.parentID == nil)
}

private actor MemoryGoalRepository: GoalRepository {
    private var stored: [UUID: Goal] = [:]

    func goals(for periodKey: PeriodKey) async throws -> [Goal] {
        stored.values.filter { $0.periodKey == periodKey }
    }

    func allGoals() async throws -> [Goal] { Array(stored.values) }
    func goal(id: UUID) async throws -> Goal? { stored[id] }
    func descendants(of id: UUID) async throws -> [Goal] {
        GoalCascade.descendants(of: id, in: Array(stored.values))
    }
    func ancestors(of id: UUID) async throws -> [Goal] {
        GoalCascade.ancestors(of: id, in: Array(stored.values))
    }
    func save(_ goal: Goal) async throws {
        var snapshot = stored.values.filter { $0.id != goal.id }
        snapshot.append(goal)
        let prior = stored[goal.id]
        try GoalCascade.validateSave(goal, replacing: prior, in: Array(snapshot))
        stored[goal.id] = goal
    }
    func saveAll(_ goals: [Goal]) async throws { for goal in goals { try await save(goal) } }
    func delete(id: UUID) async throws { stored.removeValue(forKey: id) }
}
