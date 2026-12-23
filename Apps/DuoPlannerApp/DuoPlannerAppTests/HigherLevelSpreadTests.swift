import Foundation
import SwiftData
import Testing
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
@Test func monthSpreadLoadsWeekSummariesAndCascadePins() async throws {
    let month = try #require(PeriodKey(rawValue: "2026-04"))
    let (repo, container) = try makeRepository()
    defer { _ = container }
    let year = Goal(title: "Year ship", periodKey: try #require(PeriodKey(rawValue: "2026")))
    let quarter = Goal(title: "Quarter ship", periodKey: try #require(PeriodKey(rawValue: "2026-Q2")))
    let monthGoal = Goal(title: "Month ship", periodKey: month)
    let weekGoal = Goal(
        title: "Week ship",
        periodKey: try #require(PeriodKey(rawValue: "2026-W16")),
        status: .completed
    )
    try await repo.save(year)
    try await repo.save(quarter)
    try await repo.save(monthGoal)
    try await repo.save(weekGoal)

    let session = SpreadSession(repository: repo, calendar: StubCalendarEventProvider(status: .denied))
    await session.load(period: month)
    #expect(session.goals.map(\.title) == ["Month ship"])
    #expect(session.childSummaries.map(\.period.rawValue).contains("2026-W16"))
    #expect(session.childSummaries.first { $0.period.rawValue == "2026-W16" }?.goalCount == 1)
    #expect(session.cascadeGoals.map(\.title) == ["Year ship", "Quarter ship"])

    await session.pin(monthGoal, to: year.id, period: month)
    #expect(session.goals.first?.parentID == year.id)
    #expect(session.parentCandidates(for: session.goals[0]).map(\.title).contains("Year ship"))
}

@MainActor
@Test func quarterYearAndLifeSpreadsLoadChildSummaries() async throws {
    let (repo, container) = try makeRepository()
    defer { _ = container }
    try await repo.save(Goal(title: "Life", periodKey: .life))
    try await repo.save(Goal(title: "Year", periodKey: try #require(PeriodKey(rawValue: "2026"))))
    try await repo.save(Goal(title: "Quarter", periodKey: try #require(PeriodKey(rawValue: "2026-Q2"))))
    try await repo.save(Goal(title: "Month", periodKey: try #require(PeriodKey(rawValue: "2026-04"))))
    let session = SpreadSession(repository: repo, calendar: StubCalendarEventProvider(status: .denied))

    await session.load(period: try #require(PeriodKey(rawValue: "2026-Q2")))
    #expect(session.childSummaries.map(\.period.rawValue) == ["2026-04", "2026-05", "2026-06"])
    #expect(session.cascadeGoals.map(\.title) == ["Life", "Year"])

    await session.load(period: try #require(PeriodKey(rawValue: "2026")))
    #expect(session.childSummaries.map(\.period.rawValue) == ["2026-Q1", "2026-Q2", "2026-Q3", "2026-Q4"])
    #expect(session.goals.map(\.title) == ["Year"])

    await session.load(period: .life)
    #expect(session.goals.map(\.title) == ["Life"])
    #expect(session.childSummaries.map(\.period.rawValue) == ["2026"])
    #expect((session.progressByGoal[session.goals[0].id] ?? -1) >= 0)
}

@MainActor
@Test func cascadePinRejectsInvalidParentAndKeepsExistingLink() async throws {
    let month = try #require(PeriodKey(rawValue: "2026-04"))
    let (repo, container) = try makeRepository()
    defer { _ = container }
    let year = Goal(title: "Year", periodKey: try #require(PeriodKey(rawValue: "2026")))
    var monthGoal = Goal(title: "Month", periodKey: month, parentID: year.id)
    try await repo.save(year)
    try await repo.save(monthGoal)
    let session = SpreadSession(repository: repo, calendar: StubCalendarEventProvider(status: .denied))
    await session.load(period: month)

    let otherYear = Goal(title: "Other", periodKey: try #require(PeriodKey(rawValue: "2025")))
    try await repo.save(otherYear)
    monthGoal = try #require(session.goals.first)
    await session.pin(monthGoal, to: otherYear.id, period: month)
    #expect(session.lastErrorMessage == SpreadSession.updateGoalLinkErrorMessage)
    #expect(session.goals.first?.parentID == year.id)
}

@MainActor
@Test func dayAndWeekSpreadsLoadPinnedCascadeGoals() async throws {
    let day = try #require(PeriodKey(rawValue: "2026-04-15"))
    let week = try #require(PeriodKey(rawValue: "2026-W16"))
    let (repo, container) = try makeRepository()
    defer { _ = container }
    try await repo.save(Goal(title: "Year", periodKey: try #require(PeriodKey(rawValue: "2026"))))
    try await repo.save(Goal(title: "Week", periodKey: week))
    try await repo.save(Goal(title: "Day", periodKey: day))
    let session = SpreadSession(repository: repo, calendar: StubCalendarEventProvider(status: .denied))

    await session.load(period: week)
    #expect(session.cascadeGoals.map(\.title) == ["Year"])

    await session.load(period: day)
    #expect(session.cascadeGoals.map(\.title) == ["Year", "Week"])
}

@MainActor
private func makeRepository() throws -> (SwiftDataGoalRepository, ModelContainer) {
    let schema = Schema(versionedSchema: DuoPlannerSchemaV2.self)
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    let container = try ModelContainer(
        for: schema,
        migrationPlan: DuoPlannerMigrationPlan.self,
        configurations: config
    )
    return (SwiftDataGoalRepository(context: container.mainContext), container)
}
