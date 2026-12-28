import SwiftData

enum DuoPlannerSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [GoalRecord.self] }
}

enum DuoPlannerMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [DuoPlannerSchemaV1.self, DuoPlannerSchemaV2.self, DuoPlannerSchemaV3.self]
    }
    static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: DuoPlannerSchemaV1.self, toVersion: DuoPlannerSchemaV2.self),
            .lightweight(fromVersion: DuoPlannerSchemaV2.self, toVersion: DuoPlannerSchemaV3.self)
        ]
    }
}
