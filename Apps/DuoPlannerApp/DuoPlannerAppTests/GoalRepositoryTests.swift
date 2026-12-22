import SwiftData
import XCTest
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
final class GoalRepositoryTests: XCTestCase {
    func testCRUDFetchByPeriodAndDelete() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let stamp = Date(timeIntervalSince1970: 1_775_000_000)
        let goal = Goal(
            title: "April focus",
            periodKey: try XCTUnwrap(PeriodKey(rawValue: "2026-04")),
            sortOrder: 1,
            updatedAt: stamp
        )

        try await repo.save(goal)
        let fetched = try await repo.goal(id: goal.id)
        XCTAssertEqual(fetched?.title, "April focus")
        XCTAssertEqual(fetched?.periodKey.rawValue, "2026-04")
        XCTAssertEqual(fetched?.updatedAt, stamp)

        let periodGoals = try await repo.goals(for: goal.periodKey)
        XCTAssertEqual(periodGoals.map(\.id), [goal.id])
        let all = try repo.all()
        XCTAssertEqual(all.count, 1)

        var updated = goal
        updated.title = "April ship"
        try await repo.save(updated)
        let afterUpdate = try await repo.goal(id: goal.id)
        XCTAssertEqual(afterUpdate?.title, "April ship")

        try await repo.delete(id: goal.id)
        let afterDelete = try await repo.goal(id: goal.id)
        let remaining = try repo.all()
        XCTAssertNil(afterDelete)
        XCTAssertTrue(remaining.isEmpty)
    }

    func testParentChildPersistenceRoundTrip() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let year = Goal(title: "Year", periodKey: try XCTUnwrap(PeriodKey(rawValue: "2026")))
        let quarter = Goal(
            title: "Quarter",
            periodKey: try XCTUnwrap(PeriodKey(rawValue: "2026-Q2")),
            parentID: year.id
        )
        try await repo.save(year)
        try await repo.save(quarter)

        let stored = try await repo.goal(id: quarter.id)
        XCTAssertEqual(stored?.parentID, year.id)
        let kids = try repo.children(of: year.id)
        XCTAssertEqual(kids.map(\.id), [quarter.id])
        let ancestors = try await repo.ancestors(of: quarter.id)
        XCTAssertEqual(ancestors.map(\.id), [year.id])
        let descendants = try await repo.descendants(of: year.id)
        XCTAssertEqual(descendants.map(\.id), [quarter.id])
    }

    func testInvalidCascadeIsRejectedOnSave() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let year = Goal(title: "Year", periodKey: try XCTUnwrap(PeriodKey(rawValue: "2026")))
        try await repo.save(year)

        let mismatched = Goal(
            title: "Wrong year",
            periodKey: try XCTUnwrap(PeriodKey(rawValue: "2025-Q1")),
            parentID: year.id
        )
        do {
            try await repo.save(mismatched)
            XCTFail("Expected cascade rejection")
        } catch let error as GoalCascadeError {
            XCTAssertEqual(error, .periodNotContained)
        }

        var cycleYear = year
        let quarter = Goal(
            title: "Quarter",
            periodKey: try XCTUnwrap(PeriodKey(rawValue: "2026-Q2")),
            parentID: year.id
        )
        try await repo.save(quarter)
        cycleYear.parentID = quarter.id
        do {
            try await repo.save(cycleYear)
            XCTFail("Expected cycle rejection")
        } catch let error as GoalCascadeError {
            XCTAssertEqual(error, .cycle)
        }
    }

    private func makeRepository() throws -> (SwiftDataGoalRepository, ModelContainer) {
        let schema = Schema(versionedSchema: DuoPlannerSchemaV1.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: DuoPlannerMigrationPlan.self,
            configurations: config
        )
        return (SwiftDataGoalRepository(context: container.mainContext), container)
    }
}
