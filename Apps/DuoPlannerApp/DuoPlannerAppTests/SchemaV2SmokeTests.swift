import SwiftData
import XCTest
@testable import DuoPlannerApp

final class SchemaV2SmokeTests: XCTestCase {
    func testInMemoryV2ContainerInsertsAndFetchesAllModels() throws {
        let schema = Schema(versionedSchema: DuoPlannerSchemaV2.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: DuoPlannerMigrationPlan.self,
            configurations: config
        )
        XCTAssertEqual(DuoPlannerSchemaV2.versionIdentifier, Schema.Version(2, 0, 0))
        XCTAssertNotNil(container)

        let context = ModelContext(container)

        let goal = DuoPlannerSchemaV2.GoalRecord()
        goal.title = "V2 goal"
        context.insert(goal)

        let task = DuoPlannerSchemaV2.TaskRecord()
        task.title = "Linked task"
        task.goal = goal
        context.insert(task)

        let reflection = DuoPlannerSchemaV2.ReflectionRecord()
        reflection.periodKey = "2026-04-15"
        reflection.wins = "Shipped schema"
        context.insert(reflection)

        let vision = DuoPlannerSchemaV2.VisionEntryRecord()
        vision.vision = "Ideal self"
        context.insert(vision)

        try context.save()

        let goals = try context.fetch(FetchDescriptor<DuoPlannerSchemaV2.GoalRecord>())
        XCTAssertEqual(goals.count, 1)
        XCTAssertEqual(goals.first?.title, "V2 goal")
        XCTAssertEqual(goals.first?.tasks?.count, 1)
        XCTAssertEqual(goals.first?.tasks?.first?.title, "Linked task")

        let tasks = try context.fetch(FetchDescriptor<DuoPlannerSchemaV2.TaskRecord>())
        XCTAssertEqual(tasks.count, 1)
        XCTAssertEqual(tasks.first?.goal?.id, goal.id)

        let reflections = try context.fetch(FetchDescriptor<DuoPlannerSchemaV2.ReflectionRecord>())
        XCTAssertEqual(reflections.count, 1)
        XCTAssertEqual(reflections.first?.wins, "Shipped schema")

        let visions = try context.fetch(FetchDescriptor<DuoPlannerSchemaV2.VisionEntryRecord>())
        XCTAssertEqual(visions.count, 1)
        XCTAssertEqual(visions.first?.vision, "Ideal self")
    }
}
