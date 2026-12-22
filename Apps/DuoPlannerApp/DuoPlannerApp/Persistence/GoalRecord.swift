import DuoPlannerCore
import Foundation
import SwiftData

@Model
final class GoalRecord {
    var id: UUID = UUID()
    var title: String = ""
    var levelRaw: String = TimeframeLevel.life.rawValue
    var periodKey: String = PeriodKey.life.rawValue
    var statusRaw: String = GoalStatus.active.rawValue
    var sortOrder: Int = 0
    var updatedAt: Date = Date()
    var parent: GoalRecord?
    @Relationship(deleteRule: .nullify, inverse: \GoalRecord.parent)
    var children: [GoalRecord]? = []

    init() {}
}
