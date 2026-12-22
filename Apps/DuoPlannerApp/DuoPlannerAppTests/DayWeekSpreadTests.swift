import Foundation
import SwiftData
import Testing
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
@Test func daySpreadLoadsStubEventsAndSwiftDataGoals() async throws {
    let day = try #require(PeriodKey(rawValue: "2026-04-15"))
    let (repo, container) = try makeRepository()
    defer { _ = container }
    let goal = Goal(title: "Ship day spread", periodKey: day)
    try await repo.save(goal)
    let range = try #require(day.dateInterval())
    let stub = StubCalendarEventProvider(
        status: .authorized,
        events: [
            CalendarEventItem(
                id: "review",
                title: "Review",
                start: range.start.addingTimeInterval(3_600),
                end: range.start.addingTimeInterval(7_200)
            ),
        ]
    )
    let session = SpreadSession(repository: repo, calendar: stub)
    await session.load(period: day)
    #expect(session.goals.map(\.title) == ["Ship day spread"])
    #expect(session.events.map(\.id) == ["review"])
    #expect(session.authStatus == .authorized)

    session.draftTitle = "Follow up"
    await session.addGoal(period: day)
    #expect(session.goals.map(\.title).sorted() == ["Follow up", "Ship day spread"])

    let loaded = try #require(session.goals.first { $0.title == "Ship day spread" })
    await session.toggle(loaded, period: day)
    #expect(session.goals.first { $0.id == loaded.id }?.status == .completed)
}

@MainActor
@Test func weekSpreadLoadsRolledUpProgressAndDayEventHighlights() async throws {
    let week = try #require(PeriodKey(rawValue: "2026-W16"))
    let day = try #require(PeriodKey(rawValue: "2026-04-15"))
    let (repo, container) = try makeRepository()
    defer { _ = container }
    let weekGoal = Goal(title: "Week ship", periodKey: week)
    let dayGoal = Goal(title: "Day ship", periodKey: day, parentID: weekGoal.id, status: .completed)
    try await repo.save(weekGoal)
    try await repo.save(dayGoal)
    let dayRange = try #require(day.dateInterval())
    let stub = StubCalendarEventProvider(
        status: .authorized,
        events: [
            CalendarEventItem(
                id: "wed",
                title: "Wednesday sync",
                start: dayRange.start.addingTimeInterval(3_600),
                end: dayRange.start.addingTimeInterval(5_400)
            ),
        ]
    )
    let session = SpreadSession(repository: repo, calendar: stub)
    await session.load(period: week)
    #expect(session.goals.map(\.id) == [weekGoal.id])
    #expect(session.progressByGoal[weekGoal.id] == 1)
    #expect(session.events(on: day).map(\.id) == ["wed"])
    #expect(week.containedDays().count == 7)
}

@MainActor
@Test func dayWeekSpreadDoesNotFetchEventsUntilCalendarIsAuthorized() async throws {
    let day = try #require(PeriodKey(rawValue: "2026-04-15"))
    let (repo, container) = try makeRepository()
    defer { _ = container }
    try await repo.save(Goal(title: "Keep going", periodKey: day))
    let range = try #require(day.dateInterval())
    let stub = StubCalendarEventProvider(
        status: .notDetermined,
        events: [
            CalendarEventItem(id: "secret", title: "Secret", start: range.start, end: range.end),
        ]
    )
    let session = SpreadSession(repository: repo, calendar: stub)
    await session.load(period: day)
    #expect(session.authStatus == .notDetermined)
    #expect(session.events.isEmpty)
    #expect(session.goals.map(\.title) == ["Keep going"])
    #expect(await stub.authStatus == .notDetermined)

    await session.connectCalendar(period: day)
    #expect(session.authStatus == .authorized)
    #expect(session.events.map(\.id) == ["secret"])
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
