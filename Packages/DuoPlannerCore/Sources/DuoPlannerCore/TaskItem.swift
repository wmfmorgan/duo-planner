import Foundation

public struct TaskItem: Identifiable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var notes: String?
    public var status: GoalStatus
    public var dueDate: Date?
    public var tags: [String]
    public var sortOrder: Int
    public var goalID: UUID?
    public var updatedAt: Date

    public init(
        id: UUID = UUID(), title: String, notes: String? = nil, status: GoalStatus = .toDo,
        dueDate: Date? = nil, tags: [String] = [], sortOrder: Int = 0, goalID: UUID? = nil,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.status = status
        self.dueDate = dueDate
        self.tags = tags
        self.sortOrder = sortOrder
        self.goalID = goalID
        self.updatedAt = updatedAt
    }
}
