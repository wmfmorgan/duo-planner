import SwiftData

enum DuoPlannerSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [GoalRecord.self] }
}

enum DuoPlannerMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [DuoPlannerSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}
