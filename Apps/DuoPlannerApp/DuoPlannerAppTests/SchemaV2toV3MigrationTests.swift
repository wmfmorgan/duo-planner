import SwiftData
import XCTest
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
final class SchemaV2toV3MigrationTests: XCTestCase {
    func testOnDiskV2StoreMigratesAndRoundTripsRolloverReviewDay() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("duo-planner.store")

        let parentID = UUID()
        let childID = UUID()
        let taskID = UUID()
        let reflectionID = UUID()
        let visionID = UUID()
        try seedV2Store(
            at: url,
            parentID: parentID,
            childID: childID,
            taskID: taskID,
            reflectionID: reflectionID,
            visionID: visionID
        )

        let schema = Schema(versionedSchema: DuoPlannerSchemaV3.self)
        let config = ModelConfiguration(schema: schema, url: url)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: DuoPlannerMigrationPlan.self,
            configurations: config
        )
        let context = container.mainContext
        let goals = try context.fetch(FetchDescriptor<DuoPlannerSchemaV3.GoalRecord>())
        XCTAssertEqual(goals.count, 2)
        let parent = try XCTUnwrap(goals.first { $0.id == parentID })
        let child = try XCTUnwrap(goals.first { $0.id == childID })
        XCTAssertEqual(parent.title, "V2 parent")
        XCTAssertEqual(child.title, "V2 child")
        XCTAssertEqual(child.parent?.id, parentID)
        XCTAssertNil(parent.rolloverReviewDay)
        XCTAssertNil(child.rolloverReviewDay)

        let tasks = try context.fetch(FetchDescriptor<DuoPlannerSchemaV3.TaskRecord>())
        XCTAssertEqual(tasks.map(\.id), [taskID])
        XCTAssertEqual(tasks.first?.title, "Linked task")
        XCTAssertEqual(tasks.first?.goal?.id, parentID)

        let reflections = try context.fetch(FetchDescriptor<DuoPlannerSchemaV3.ReflectionRecord>())
        XCTAssertEqual(reflections.map(\.id), [reflectionID])
        XCTAssertEqual(reflections.first?.wins, "Kept reflection")

        let visions = try context.fetch(FetchDescriptor<DuoPlannerSchemaV3.VisionEntryRecord>())
        XCTAssertEqual(visions.map(\.id), [visionID])
        XCTAssertEqual(visions.first?.vision, "Kept vision")

        let repo = SwiftDataGoalRepository(context: context)
        let fetchedParent = try await repo.goal(id: parentID)
        let mappedParent = try XCTUnwrap(fetchedParent)
        XCTAssertNil(mappedParent.rolloverReviewDay)
        let fetchedChild = try await repo.goal(id: childID)
        XCTAssertNil(fetchedChild?.rolloverReviewDay)

        var reviewed = mappedParent
        reviewed.rolloverReviewDay = try XCTUnwrap(PeriodKey(rawValue: "2026-04-04"))
        try await repo.save(reviewed)
        let reloaded = try await repo.goal(id: parentID)
        XCTAssertEqual(reloaded?.rolloverReviewDay?.rawValue, "2026-04-04")
        XCTAssertEqual(parent.rolloverReviewDay, "2026-04-04")
    }

    private func seedV2Store(
        at url: URL,
        parentID: UUID,
        childID: UUID,
        taskID: UUID,
        reflectionID: UUID,
        visionID: UUID
    ) throws {
        let schema = Schema(versionedSchema: DuoPlannerSchemaV2.self)
        let config = ModelConfiguration(schema: schema, url: url)
        let container = try ModelContainer(for: schema, configurations: config)
        let context = ModelContext(container)

        let parent = DuoPlannerSchemaV2.GoalRecord()
        parent.id = parentID
        parent.title = "V2 parent"
        parent.levelRaw = TimeframeLevel.day.rawValue
        parent.periodKey = "2026-04-03"
        parent.statusRaw = GoalStatus.doing.rawValue
        context.insert(parent)

        let child = DuoPlannerSchemaV2.GoalRecord()
        child.id = childID
        child.title = "V2 child"
        child.levelRaw = TimeframeLevel.day.rawValue
        child.periodKey = "2026-04-03"
        child.statusRaw = GoalStatus.toDo.rawValue
        child.parent = parent
        context.insert(child)

        let task = DuoPlannerSchemaV2.TaskRecord()
        task.id = taskID
        task.title = "Linked task"
        task.goal = parent
        context.insert(task)

        let reflection = DuoPlannerSchemaV2.ReflectionRecord()
        reflection.id = reflectionID
        reflection.levelRaw = TimeframeLevel.day.rawValue
        reflection.periodKey = "2026-04-03"
        reflection.wins = "Kept reflection"
        context.insert(reflection)

        let vision = DuoPlannerSchemaV2.VisionEntryRecord()
        vision.id = visionID
        vision.kindRaw = VisionKind.oneYear.rawValue
        vision.vision = "Kept vision"
        context.insert(vision)

        try context.save()
    }
}
