import SwiftData
import XCTest
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
final class SchemaV1toV2MigrationTests: XCTestCase {
    func testOnDiskV1StoreMigratesLegacyStatusesAndDefaults() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("duo-planner.store")

        let parentID = UUID()
        let childID = UUID()
        let doneID = UUID()
        let archivedID = UUID()
        try seedV1Store(
            at: url,
            parentID: parentID,
            childID: childID,
            doneID: doneID,
            archivedID: archivedID
        )

        let schema = Schema(versionedSchema: DuoPlannerSchemaV3.self)
        let config = ModelConfiguration(schema: schema, url: url)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: DuoPlannerMigrationPlan.self,
            configurations: config
        )
        let context = container.mainContext
        let records = try context.fetch(FetchDescriptor<DuoPlannerSchemaV3.GoalRecord>())
        XCTAssertEqual(records.count, 4)

        let parent = try XCTUnwrap(records.first { $0.id == parentID })
        let child = try XCTUnwrap(records.first { $0.id == childID })
        let done = try XCTUnwrap(records.first { $0.id == doneID })
        let archived = try XCTUnwrap(records.first { $0.id == archivedID })

        XCTAssertEqual(parent.title, "Active parent")
        XCTAssertEqual(parent.statusRaw, "active")
        XCTAssertEqual(child.parent?.id, parentID)
        XCTAssertEqual(done.statusRaw, "completed")
        XCTAssertEqual(archived.statusRaw, "archived")
        XCTAssertNil(parent.goalDescription)
        XCTAssertNil(parent.motivation)
        XCTAssertNil(parent.domainRaw)
        XCTAssertEqual(parent.tags, [])
        XCTAssertNil(parent.rolledOverFromPeriodKey)
        XCTAssertNil(parent.rolloverReviewDay)
        XCTAssertEqual(parent.tasks ?? [], [])

        let repo = SwiftDataGoalRepository(context: context)
        let fetchedParent = try await repo.goal(id: parentID)
        let fetchedDone = try await repo.goal(id: doneID)
        let fetchedArchived = try await repo.goal(id: archivedID)
        let mappedParent = try XCTUnwrap(fetchedParent)
        let mappedDone = try XCTUnwrap(fetchedDone)
        let mappedArchived = try XCTUnwrap(fetchedArchived)
        XCTAssertEqual(mappedParent.status, .toDo)
        XCTAssertEqual(mappedDone.status, .done)
        XCTAssertEqual(mappedArchived.status, .cancelled)
        XCTAssertEqual(mappedParent.tags, [])
        XCTAssertNil(mappedParent.goalDescription)
        XCTAssertNil(mappedParent.rolloverReviewDay)

        try await repo.save(mappedParent)
        try await repo.save(mappedDone)
        try await repo.save(mappedArchived)
        XCTAssertEqual(parent.statusRaw, "toDo")
        XCTAssertEqual(done.statusRaw, "done")
        XCTAssertEqual(archived.statusRaw, "cancelled")
    }

    private func seedV1Store(
        at url: URL,
        parentID: UUID,
        childID: UUID,
        doneID: UUID,
        archivedID: UUID
    ) throws {
        let schema = Schema(versionedSchema: DuoPlannerSchemaV1.self)
        let config = ModelConfiguration(schema: schema, url: url)
        let container = try ModelContainer(for: schema, configurations: config)
        let context = ModelContext(container)

        let parent = GoalRecord()
        parent.id = parentID
        parent.title = "Active parent"
        parent.levelRaw = TimeframeLevel.year.rawValue
        parent.periodKey = "2026"
        parent.statusRaw = "active"
        context.insert(parent)

        let child = GoalRecord()
        child.id = childID
        child.title = "Active child"
        child.levelRaw = TimeframeLevel.quarter.rawValue
        child.periodKey = "2026-Q2"
        child.statusRaw = "active"
        child.parent = parent
        context.insert(child)

        let done = GoalRecord()
        done.id = doneID
        done.title = "Completed"
        done.levelRaw = TimeframeLevel.month.rawValue
        done.periodKey = "2026-04"
        done.statusRaw = "completed"
        context.insert(done)

        let archived = GoalRecord()
        archived.id = archivedID
        archived.title = "Archived"
        archived.levelRaw = TimeframeLevel.week.rawValue
        archived.periodKey = "2026-W14"
        archived.statusRaw = "archived"
        context.insert(archived)

        try context.save()
    }
}
