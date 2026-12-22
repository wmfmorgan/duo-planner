import Foundation

public enum GoalStatus: String, Sendable, Codable {
    case active, completed, archived
}

public struct Goal: Identifiable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var level: TimeframeLevel
    public var periodKey: PeriodKey
    public var parentID: UUID?
    public var status: GoalStatus
    public var sortOrder: Int
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        level: TimeframeLevel? = nil,
        periodKey: PeriodKey,
        parentID: UUID? = nil,
        status: GoalStatus = .active,
        sortOrder: Int = 0,
        updatedAt: Date = Date()
    ) {
        let level = level ?? periodKey.level
        precondition(level == periodKey.level)
        self.id = id
        self.title = title
        self.level = level
        self.periodKey = periodKey
        self.parentID = parentID
        self.status = status
        self.sortOrder = sortOrder
        self.updatedAt = updatedAt
    }
}
