import Foundation

public struct GoalFilter: Equatable, Sendable {
    public var domain: LifeDomain?
    public var status: GoalStatus?
    public var level: TimeframeLevel?
    public var tag: String?
    public var query: String?

    public init(
        domain: LifeDomain? = nil, status: GoalStatus? = nil, level: TimeframeLevel? = nil,
        tag: String? = nil, query: String? = nil
    ) {
        self.domain = domain
        self.status = status
        self.level = level
        self.tag = tag
        self.query = query
    }
}

public enum TaskListFilter: String, Sendable, CaseIterable {
    case all, today, standalone, goalLinked, doing, done
}

public protocol TaskRepository: Sendable {
    func tasks(matching filter: TaskListFilter, today: PeriodKey?) async throws -> [TaskItem]
    func save(_ task: TaskItem) async throws
    func delete(id: UUID) async throws
    func link(taskID: UUID, to goalID: UUID?) async throws
}

public protocol ReflectionRepository: Sendable {
    func append(_ reflection: Reflection) async throws
    func reflections(level: TimeframeLevel?, periodKey: PeriodKey?) async throws -> [Reflection]
}

public protocol VisionRepository: Sendable {
    func entry(for kind: VisionKind) async throws -> VisionEntry?
    func save(_ entry: VisionEntry) async throws
}

public protocol RolloverStore: Sendable {
    func rolloverCandidates(today: PeriodKey) async throws -> [Goal]
    func applyPeriodMoves(_ goals: [Goal]) async throws
    func goal(id: UUID) async throws -> Goal?
    func allGoals() async throws -> [Goal]
}

public protocol RolloverService: Sendable {
    func runRollover(today: PeriodKey) async throws -> [Goal]
    func apply(_ choice: RolloverChoice, to goalID: UUID, today: PeriodKey) async throws
    func applyReview(_ choices: [UUID: RolloverChoice], today: PeriodKey) async throws
}
