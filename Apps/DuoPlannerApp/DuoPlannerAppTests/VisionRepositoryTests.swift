import SwiftData
import XCTest
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
final class VisionRepositoryTests: XCTestCase {
    func testMissingKindReturnsNil() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let missing = try await repo.entry(for: .idealSelf)
        XCTAssertNil(missing)
    }

    func testSaveAndLoadIdealSelfAndYearMe() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let stamp = Date(timeIntervalSince1970: 1_775_000_000)
        let ideal = VisionEntry(
            kind: .idealSelf, success: "Calm", principles: "Kind", nonNegotiables: "Sleep",
            regretsToAvoid: "Rush", updatedAt: stamp
        )
        let tenYear = VisionEntry(
            kind: .tenYear, vision: "Teach", gaps: "Time", nextSteps: "Draft", updatedAt: stamp
        )
        try await repo.save(ideal)
        try await repo.save(tenYear)

        let loadedIdealValue = try await repo.entry(for: .idealSelf)
        let loadedYearValue = try await repo.entry(for: .tenYear)
        let loadedIdeal = try XCTUnwrap(loadedIdealValue)
        let loadedYear = try XCTUnwrap(loadedYearValue)
        XCTAssertEqual(loadedIdeal.success, "Calm")
        XCTAssertEqual(loadedIdeal.principles, "Kind")
        XCTAssertEqual(loadedIdeal.nonNegotiables, "Sleep")
        XCTAssertEqual(loadedIdeal.regretsToAvoid, "Rush")
        XCTAssertEqual(loadedIdeal.updatedAt, stamp)
        XCTAssertEqual(loadedYear.vision, "Teach")
        XCTAssertEqual(loadedYear.gaps, "Time")
        XCTAssertEqual(loadedYear.nextSteps, "Draft")
    }

    func testSecondSaveForSameKindUpdatesInPlace() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let first = VisionEntry(kind: .fiveYear, vision: "Draft")
        try await repo.save(first)
        let updated = VisionEntry(kind: .fiveYear, vision: "Revised", gaps: "Focus", nextSteps: "Ship")
        try await repo.save(updated)

        let loadedValue = try await repo.entry(for: .fiveYear)
        let loaded = try XCTUnwrap(loadedValue)
        XCTAssertEqual(loaded.id, first.id)
        XCTAssertEqual(loaded.vision, "Revised")
        XCTAssertEqual(loaded.gaps, "Focus")
        let records = try container.mainContext.fetch(FetchDescriptor<DuoPlannerSchemaV2.VisionEntryRecord>())
        XCTAssertEqual(records.filter { $0.kindRaw == VisionKind.fiveYear.rawValue }.count, 1)
    }

    func testSaveRemovesDuplicateRowsForSameKindOnly() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        let context = container.mainContext
        let older = DuoPlannerSchemaV2.VisionEntryRecord()
        older.kindRaw = VisionKind.idealSelf.rawValue
        older.success = "Old"
        older.updatedAt = Date(timeIntervalSince1970: 100)
        let newer = DuoPlannerSchemaV2.VisionEntryRecord()
        newer.kindRaw = VisionKind.idealSelf.rawValue
        newer.success = "Mid"
        newer.updatedAt = Date(timeIntervalSince1970: 200)
        let otherKind = DuoPlannerSchemaV2.VisionEntryRecord()
        otherKind.kindRaw = VisionKind.oneYear.rawValue
        otherKind.vision = "Year untouched"
        otherKind.updatedAt = Date(timeIntervalSince1970: 50)
        context.insert(older)
        context.insert(newer)
        context.insert(otherKind)
        try context.save()
        let keptRowID = newer.id

        try await repo.save(VisionEntry(kind: .idealSelf, success: "Fresh"))

        let records = try context.fetch(FetchDescriptor<DuoPlannerSchemaV2.VisionEntryRecord>())
        let idealRows = records.filter { $0.kindRaw == VisionKind.idealSelf.rawValue }
        XCTAssertEqual(idealRows.count, 1)
        XCTAssertEqual(idealRows[0].id, keptRowID)
        XCTAssertEqual(idealRows[0].success, "Fresh")
        XCTAssertEqual(records.filter { $0.kindRaw == VisionKind.oneYear.rawValue }.count, 1)
        XCTAssertEqual(records.first { $0.kindRaw == VisionKind.oneYear.rawValue }?.vision, "Year untouched")
    }

    func testDistinctKindsDoNotClobberEachOther() async throws {
        let (repo, container) = try makeRepository()
        defer { _ = container }
        try await repo.save(VisionEntry(kind: .oneYear, vision: "Year"))
        try await repo.save(VisionEntry(kind: .idealSelf, success: "Self"))
        try await repo.save(VisionEntry(kind: .oneYear, vision: "Year 2"))

        let yearValue = try await repo.entry(for: .oneYear)
        let idealValue = try await repo.entry(for: .idealSelf)
        let year = try XCTUnwrap(yearValue)
        let ideal = try XCTUnwrap(idealValue)
        XCTAssertEqual(year.vision, "Year 2")
        XCTAssertEqual(ideal.success, "Self")
        let records = try container.mainContext.fetch(FetchDescriptor<DuoPlannerSchemaV2.VisionEntryRecord>())
        XCTAssertEqual(records.count, 2)
    }

    private func makeRepository() throws -> (SwiftDataVisionRepository, ModelContainer) {
        let schema = Schema(versionedSchema: DuoPlannerSchemaV2.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: DuoPlannerMigrationPlan.self,
            configurations: config
        )
        return (SwiftDataVisionRepository(context: container.mainContext), container)
    }
}
