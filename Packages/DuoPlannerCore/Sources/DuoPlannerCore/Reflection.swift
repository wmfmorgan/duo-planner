import Foundation

public struct Reflection: Identifiable, Hashable, Sendable {
    public var id: UUID
    public var level: TimeframeLevel
    public var periodKey: PeriodKey
    public var wins: String?
    public var improvements: String?
    public var createdAt: Date

    public init(
        id: UUID = UUID(), level: TimeframeLevel? = nil, periodKey: PeriodKey,
        wins: String? = nil, improvements: String? = nil, createdAt: Date = Date()
    ) {
        let level = level ?? periodKey.level
        precondition(level == periodKey.level && [.day, .week, .month, .quarter].contains(level))
        self.id = id
        self.level = level
        self.periodKey = periodKey
        self.wins = wins
        self.improvements = improvements
        self.createdAt = createdAt
    }
}
