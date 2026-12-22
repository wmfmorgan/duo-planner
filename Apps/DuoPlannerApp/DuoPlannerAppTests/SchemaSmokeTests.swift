import SwiftData
import XCTest
@testable import DuoPlannerApp

final class SchemaSmokeTests: XCTestCase {
    func testInMemoryContainerOpens() throws {
        let schema = Schema(versionedSchema: DuoPlannerSchemaV1.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: DuoPlannerMigrationPlan.self,
            configurations: config
        )
        XCTAssertEqual(DuoPlannerMigrationPlan.stages.count, 0)
        XCTAssertEqual(DuoPlannerSchemaV1.versionIdentifier, Schema.Version(1, 0, 0))
        XCTAssertEqual(DuoPlannerMigrationPlan.schemas.count, 1)
        XCTAssertNotNil(container)

        let context = ModelContext(container)
        let record = GoalRecord()
        record.title = "Schema smoke"
        context.insert(record)
        try context.save()
        XCTAssertEqual(try context.fetch(FetchDescriptor<GoalRecord>()).count, 1)
    }
}
