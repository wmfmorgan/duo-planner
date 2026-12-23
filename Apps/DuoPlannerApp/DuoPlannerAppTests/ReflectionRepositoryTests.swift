import SwiftData
import XCTest
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
final class ReflectionRepositoryTests: XCTestCase {
    func testAppendIsAppendOnlyAndKeepsPriorEntries() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let day = try XCTUnwrap(PeriodKey(rawValue: "2026-04-04"))
        let firstStamp = Date(timeIntervalSince1970: 1_775_000_000)
        let secondStamp = Date(timeIntervalSince1970: 1_775_000_100)
        let first = Reflection(periodKey: day, wins: "Shipped", improvements: "Sleep", createdAt: firstStamp)
        let second = Reflection(periodKey: day, wins: "Reviewed", improvements: "Focus", createdAt: secondStamp)

        try await repo.append(first)
        try await repo.append(second)

        let history = try await repo.reflections(level: .day, periodKey: day)
        XCTAssertEqual(history.map(\.id), [second.id, first.id])
        XCTAssertEqual(history.last?.wins, "Shipped")
        XCTAssertEqual(history.last?.improvements, "Sleep")
        XCTAssertEqual(history.last?.createdAt, firstStamp)

        let records = try container.mainContext.fetch(FetchDescriptor<DuoPlannerSchemaV2.ReflectionRecord>())
        XCTAssertEqual(records.count, 2)
        XCTAssertEqual(records.first { $0.id == first.id }?.wins, "Shipped")
    }

    func testDuplicateAppendDoesNotOverwrite() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let day = try XCTUnwrap(PeriodKey(rawValue: "2026-04-04"))
        let original = Reflection(periodKey: day, wins: "Original")
        try await repo.append(original)

        var mutated = original
        mutated.wins = "Overwrite"
        do {
            try await repo.append(mutated)
            XCTFail("Expected duplicate rejection")
        } catch let error as ReflectionRecordMappingError {
            XCTAssertEqual(error, .duplicateID)
        }

        let history = try await repo.reflections(level: nil, periodKey: nil)
        XCTAssertEqual(history.map(\.wins), ["Original"])
    }

    func testListOrdersNewestFirstAndFiltersLevelAndPeriod() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let day = try XCTUnwrap(PeriodKey(rawValue: "2026-04-04"))
        let week = try XCTUnwrap(PeriodKey(rawValue: "2026-W14"))
        let older = Reflection(
            periodKey: day, wins: "Older day", createdAt: Date(timeIntervalSince1970: 10)
        )
        let newer = Reflection(
            periodKey: day, wins: "Newer day", createdAt: Date(timeIntervalSince1970: 20)
        )
        let weekly = Reflection(
            periodKey: week, wins: "Week", createdAt: Date(timeIntervalSince1970: 15)
        )
        try await repo.append(older)
        try await repo.append(weekly)
        try await repo.append(newer)

        let all = try await repo.reflections(level: nil, periodKey: nil)
        XCTAssertEqual(all.map(\.wins), ["Newer day", "Week", "Older day"])
        let days = try await repo.reflections(level: .day, periodKey: nil)
        XCTAssertEqual(days.map(\.wins), ["Newer day", "Older day"])
        let weekOnly = try await repo.reflections(level: nil, periodKey: week)
        XCTAssertEqual(weekOnly.map(\.wins), ["Week"])
    }

    private func makeRepository() throws -> (SwiftDataReflectionRepository, ModelContainer) {
        let schema = Schema(versionedSchema: DuoPlannerSchemaV2.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: DuoPlannerMigrationPlan.self,
            configurations: config
        )
        return (SwiftDataReflectionRepository(context: container.mainContext), container)
    }
}
