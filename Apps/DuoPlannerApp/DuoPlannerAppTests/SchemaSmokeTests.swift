import SwiftData
import XCTest
@testable import DuoPlannerApp

final class SchemaSmokeTests: XCTestCase {
    func testInMemoryContainerOpens() throws {
        let schema = Schema(versionedSchema: DuoPlannerSchemaV3.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: DuoPlannerMigrationPlan.self,
            configurations: config
        )
        XCTAssertEqual(DuoPlannerMigrationPlan.stages.count, 2)
        XCTAssertEqual(DuoPlannerSchemaV1.versionIdentifier, Schema.Version(1, 0, 0))
        XCTAssertEqual(DuoPlannerSchemaV2.versionIdentifier, Schema.Version(2, 0, 0))
        XCTAssertEqual(DuoPlannerSchemaV3.versionIdentifier, Schema.Version(3, 0, 0))
        XCTAssertEqual(DuoPlannerMigrationPlan.schemas.count, 3)
        XCTAssertNotNil(container)

        let context = ModelContext(container)
        let record = DuoPlannerSchemaV3.GoalRecord()
        record.title = "Schema smoke"
        context.insert(record)
        try context.save()
        XCTAssertEqual(try context.fetch(FetchDescriptor<DuoPlannerSchemaV3.GoalRecord>()).count, 1)
    }
}
