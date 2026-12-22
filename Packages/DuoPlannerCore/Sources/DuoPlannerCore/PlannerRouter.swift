import Foundation
import Observation

public enum WorkspaceMode: Equatable, Sendable {
    case spread
    case goalTree(focusedGoalID: UUID?)
}

public struct PlannerDestination: Equatable, Hashable, Sendable {
    public var spread: PeriodKey
    public var selectedGoalID: UUID?
    public var scrollAnchor: String?

    public init(spread: PeriodKey, selectedGoalID: UUID? = nil, scrollAnchor: String? = nil) {
        self.spread = spread
        self.selectedGoalID = selectedGoalID
        self.scrollAnchor = scrollAnchor
    }
}

@MainActor
@Observable
public final class PlannerRouter {
    public var activeSpread: PeriodKey
    public var mode: WorkspaceMode
    public var selectedGoalID: UUID?
    public var navStack: [PlannerDestination]
    public var activeEditorID: UUID?
    public var scrollAnchors: [PeriodKey: String]

    public init(
        activeSpread: PeriodKey = .life,
        mode: WorkspaceMode = .spread,
        selectedGoalID: UUID? = nil,
        navStack: [PlannerDestination] = [],
        activeEditorID: UUID? = nil,
        scrollAnchors: [PeriodKey: String] = [:]
    ) {
        self.activeSpread = activeSpread
        self.mode = mode
        self.selectedGoalID = selectedGoalID
        self.navStack = navStack
        self.activeEditorID = activeEditorID
        self.scrollAnchors = scrollAnchors
    }

    public var currentScrollAnchor: String? { scrollAnchors[activeSpread] }

    public func jump(to period: PeriodKey) {
        activeSpread = period
    }

    public func setScrollAnchor(_ anchor: String?) {
        if let anchor { scrollAnchors[activeSpread] = anchor }
        else { scrollAnchors.removeValue(forKey: activeSpread) }
    }

    public func openGoal(_ goal: Goal) { openGoal(id: goal.id) }

    public func openGoal(id: UUID) {
        navStack.append(
            PlannerDestination(
                spread: activeSpread,
                selectedGoalID: selectedGoalID,
                scrollAnchor: scrollAnchors[activeSpread]
            )
        )
        selectedGoalID = id
        mode = .goalTree(focusedGoalID: id)
    }

    public func showOnSpread(_ goal: Goal) {
        showOnSpread(goalID: goal.id, periodKey: goal.periodKey)
    }

    public func showOnSpread(goalID: UUID, periodKey: PeriodKey) {
        activeSpread = periodKey
        selectedGoalID = goalID
        mode = .spread
    }

    public func back() {
        guard let context = navStack.popLast() else { return }
        activeSpread = context.spread
        selectedGoalID = context.selectedGoalID
        if let anchor = context.scrollAnchor { scrollAnchors[context.spread] = anchor }
        else { scrollAnchors.removeValue(forKey: context.spread) }
        mode = .spread
    }
}
