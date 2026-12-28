import Foundation

public struct Goal: Identifiable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var level: TimeframeLevel
    public var periodKey: PeriodKey
    public var parentID: UUID?
    public var status: GoalStatus
    public var goalDescription: String?
    public var motivation: String?
    public var futureMe: String?
    public var reflection: String?
    public var dueDate: Date?
    public var domain: LifeDomain?
    public var tags: [String]
    public var sortOrder: Int
    public var rolledOverFromPeriodKey: PeriodKey?
    public var rolloverReviewDay: PeriodKey? = nil
    public var updatedAt: Date

    public init(
        id: UUID = UUID(), title: String, level: TimeframeLevel? = nil, periodKey: PeriodKey,
        parentID: UUID? = nil, status: GoalStatus = .toDo, goalDescription: String? = nil,
        motivation: String? = nil, futureMe: String? = nil, reflection: String? = nil,
        dueDate: Date? = nil, domain: LifeDomain? = nil, tags: [String] = [], sortOrder: Int = 0,
        rolledOverFromPeriodKey: PeriodKey? = nil, rolloverReviewDay: PeriodKey? = nil,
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
        self.goalDescription = goalDescription
        self.motivation = motivation
        self.futureMe = futureMe
        self.reflection = reflection
        self.dueDate = dueDate
        self.domain = domain
        self.tags = tags
        self.sortOrder = sortOrder
        self.rolledOverFromPeriodKey = rolledOverFromPeriodKey
        self.rolloverReviewDay = rolloverReviewDay
        self.updatedAt = updatedAt
    }
}
