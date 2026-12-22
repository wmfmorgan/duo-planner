import Foundation

public enum VisionKind: String, CaseIterable, Sendable, Codable {
    case idealSelf, tenYear, fiveYear, oneYear
}

public struct VisionEntry: Identifiable, Hashable, Sendable {
    public var id: UUID
    public var kind: VisionKind
    public var success: String?
    public var principles: String?
    public var nonNegotiables: String?
    public var regretsToAvoid: String?
    public var vision: String?
    public var gaps: String?
    public var nextSteps: String?
    public var updatedAt: Date

    public init(
        id: UUID = UUID(), kind: VisionKind, success: String? = nil, principles: String? = nil,
        nonNegotiables: String? = nil, regretsToAvoid: String? = nil, vision: String? = nil,
        gaps: String? = nil, nextSteps: String? = nil, updatedAt: Date = Date()
    ) {
        self.id = id
        self.kind = kind
        self.success = success
        self.principles = principles
        self.nonNegotiables = nonNegotiables
        self.regretsToAvoid = regretsToAvoid
        self.vision = vision
        self.gaps = gaps
        self.nextSteps = nextSteps
        self.updatedAt = updatedAt
    }
}
