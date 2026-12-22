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
        XCTAssertNotNil(container)
    }
}
