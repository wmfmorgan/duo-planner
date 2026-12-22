import SwiftData
import XCTest
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
final class RolloverStoreTests: XCTestCase {
    func testDayRolloverMovesOnceAndKeepsOrigin() async throws {
        let (goals, store, service, container) = try makeStack()
        defer { _ = container }
        let today = try XCTUnwrap(PeriodKey(rawValue: "2026-04-04"))
        let past = Goal(
            title: "Past",
            periodKey: try XCTUnwrap(PeriodKey(rawValue: "2026-04-03")),
            status: .doing
        )
        let done = Goal(
            title: "Done",
            periodKey: try XCTUnwrap(PeriodKey(rawValue: "2026-04-03")),
            status: .done
        )
        try await goals.save(past)
        try await goals.save(done)

        let first = try await service.runRollover(today: today)
        XCTAssertEqual(first.map(\.id), [past.id])
        let moved = try XCTUnwrap(try await goals.goal(id: past.id))
        XCTAssertEqual(moved.periodKey, today)
        XCTAssertEqual(moved.rolledOverFromPeriodKey?.rawValue, "2026-04-03")
        let untouched = try await goals.goal(id: done.id)
        XCTAssertEqual(untouched?.periodKey.rawValue, "2026-04-03")

        let second = try await service.runRollover(today: today)
        XCTAssertTrue(second.isEmpty)
        let candidates = try await store.rolloverCandidates(today: today)
        XCTAssertTrue(candidates.isEmpty)
    }

    func testApplyLoadsByIDAfterAutoRollover() async throws {
        let (goals, _, service, container) = try makeStack()
        defer { _ = container }
        let today = try XCTUnwrap(PeriodKey(rawValue: "2026-04-04"))
        let past = Goal(
            title: "Past",
            periodKey: try XCTUnwrap(PeriodKey(rawValue: "2026-04-03")),
            status: .toDo
        )
        try await goals.save(past)
        _ = try await service.runRollover(today: today)

        try await service.apply(.tomorrow, to: past.id, today: today)
        let tomorrow = try await goals.goal(id: past.id)
        XCTAssertEqual(tomorrow?.periodKey.rawValue, "2026-04-05")
        XCTAssertEqual(tomorrow?.rolledOverFromPeriodKey?.rawValue, "2026-04-03")

        try await service.apply(.cancel, to: past.id, today: today)
        let cancelled = try await goals.goal(id: past.id)
        XCTAssertEqual(cancelled?.status, .cancelled)
    }

    func testRolloverMovesDayDescendantsSharingOldPeriod() async throws {
        let (goals, _, service, container) = try makeStack()
        defer { _ = container }
        let today = try XCTUnwrap(PeriodKey(rawValue: "2026-04-04"))
        let yesterday = try XCTUnwrap(PeriodKey(rawValue: "2026-04-03"))
        let parent = Goal(title: "Parent", periodKey: yesterday, status: .doing)
        let child = Goal(title: "Done child", periodKey: yesterday, parentID: parent.id, status: .done)
        try await goals.save(parent)
        try await goals.save(child)

        let moved = try await service.runRollover(today: today)
        XCTAssertEqual(Set(moved.map(\.id)), Set([parent.id, child.id]))
        let storedParent = try await goals.goal(id: parent.id)
        let storedChild = try await goals.goal(id: child.id)
        XCTAssertEqual(storedParent?.periodKey, today)
        XCTAssertEqual(storedChild?.periodKey, today)
        XCTAssertEqual(storedChild?.rolledOverFromPeriodKey, yesterday)
    }

    private func makeStack() throws -> (
        SwiftDataGoalRepository, SwiftDataRolloverStore, DefaultRolloverService, ModelContainer
    ) {
        let schema = Schema(versionedSchema: DuoPlannerSchemaV2.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: DuoPlannerMigrationPlan.self,
            configurations: config
        )
        let goals = SwiftDataGoalRepository(context: container.mainContext)
        let store = SwiftDataRolloverStore(context: container.mainContext)
        return (goals, store, DefaultRolloverService(store: store), container)
    }
}
