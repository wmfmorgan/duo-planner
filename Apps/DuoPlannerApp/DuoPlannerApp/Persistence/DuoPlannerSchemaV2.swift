import DuoPlannerCore
import Foundation
import SwiftData

enum DuoPlannerSchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] {
        [GoalRecord.self, TaskRecord.self, ReflectionRecord.self, VisionEntryRecord.self]
    }

    @Model
    final class GoalRecord {
        var id: UUID = UUID()
        var title: String = ""
        var levelRaw: String = TimeframeLevel.life.rawValue
        var periodKey: String = PeriodKey.life.rawValue
        var statusRaw: String = GoalStatus.toDo.rawValue
        var sortOrder: Int = 0
        var updatedAt: Date = Date()
        var parent: GoalRecord?
        @Relationship(deleteRule: .nullify, inverse: \GoalRecord.parent)
        var children: [GoalRecord]? = []
        var goalDescription: String?
        var motivation: String?
        var futureMe: String?
        var reflectionNote: String?
        var dueDate: Date?
        var domainRaw: String?
        var tags: [String] = []
        var rolledOverFromPeriodKey: String?
        @Relationship(deleteRule: .nullify, inverse: \TaskRecord.goal)
        var tasks: [TaskRecord]?

        init() {}
    }

    @Model
    final class TaskRecord {
        var id: UUID = UUID()
        var title: String = ""
        var notes: String?
        var statusRaw: String = GoalStatus.toDo.rawValue
        var dueDate: Date?
        var tags: [String] = []
        var sortOrder: Int = 0
        var updatedAt: Date = Date()
        @Relationship(inverse: \GoalRecord.tasks)
        var goal: GoalRecord?

        init() {}
    }

    @Model
    final class ReflectionRecord {
        var id: UUID = UUID()
        var levelRaw: String = TimeframeLevel.day.rawValue
        var periodKey: String = ""
        var wins: String?
        var improvements: String?
        var createdAt: Date = Date()

        init() {}
    }

    @Model
    final class VisionEntryRecord {
        var id: UUID = UUID()
        var kindRaw: String = VisionKind.idealSelf.rawValue
        var success: String?
        var principles: String?
        var nonNegotiables: String?
        var regretsToAvoid: String?
        var vision: String?
        var gaps: String?
        var nextSteps: String?
        var updatedAt: Date = Date()

        init() {}
    }
}
