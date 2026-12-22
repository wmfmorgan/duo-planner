import Foundation
import Observation

public enum WorkspaceMode: Equatable, Sendable {
    case spread
    case goalTree(focusedGoalID: UUID?)
}

public enum PlannerDestination: Equatable, Hashable, Sendable {
    case spread(PeriodKey)
    case goalTree(focusedGoalID: UUID?)
}

@MainActor
@Observable
public final class PlannerRouter {
    public var activeSpread: PeriodKey
    public var mode: WorkspaceMode
    public var selectedGoalID: UUID?
    public var navStack: [PlannerDestination]
    public var activeEditorID: UUID?
    public var scrollAnchors: [String: String]

    public init(
        activeSpread: PeriodKey = .life,
        mode: WorkspaceMode = .spread,
        selectedGoalID: UUID? = nil,
        navStack: [PlannerDestination] = [],
        activeEditorID: UUID? = nil,
        scrollAnchors: [String: String] = [:]
    ) {
        self.activeSpread = activeSpread
        self.mode = mode
        self.selectedGoalID = selectedGoalID
        self.navStack = navStack
        self.activeEditorID = activeEditorID
        self.scrollAnchors = scrollAnchors
    }
}
