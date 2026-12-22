import Foundation
import SwiftData

@Model
final class GoalRecord {
    var id: UUID = UUID()
    var title: String = ""
    var levelRaw: String = "life"
    var periodKey: String = "life"
    var statusRaw: String = "active"
    var sortOrder: Int = 0
    var updatedAt: Date = Date()
    var parent: GoalRecord?
    @Relationship(deleteRule: .nullify, inverse: \GoalRecord.children)
    var children: [GoalRecord]? = []

    init() {}
}
