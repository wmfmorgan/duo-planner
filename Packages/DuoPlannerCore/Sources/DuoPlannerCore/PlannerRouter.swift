import Foundation
import Observation

public enum PlannerTab: String, CaseIterable, Equatable, Hashable, Sendable {
    case today, goals, tasks, vision

    public var title: String {
        switch self {
        case .today: "Today"
        case .goals: "Goals"
        case .tasks: "Tasks"
        case .vision: "Vision"
        }
    }

    public var symbolName: String {
        switch self {
        case .today: "calendar.day.timeline.left"
        case .goals: "list.bullet.indent"
        case .tasks: "checkmark.square"
        case .vision: "sparkles"
        }
    }
}

public enum PlannerRoute: Equatable, Hashable, Sendable {
    case goalInspector(UUID)
    case goalEditor(UUID)
    case taskInspector(UUID)

    public var isGoalEditor: Bool {
        if case .goalEditor = self { return true }
        return false
    }
}

public struct GoalEditorDraft: Equatable, Sendable {
    public var goalID: UUID
    public var title: String
    public var level: TimeframeLevel
    public var period: PeriodKey
    public var parentID: UUID?
    public var periodMoved: PeriodKey?

    public init(goal: Goal) {
        goalID = goal.id
        title = goal.title
        level = goal.level
        period = goal.periodKey
        parentID = goal.parentID
        periodMoved = nil
    }
}

public enum PresentedSheet: Equatable, Sendable {
    case rolloverReview
    case reminderLists
}

public enum TodaySegment: String, CaseIterable, Equatable, Hashable, Sendable {
    case goalsAndTasks
    case schedule

    public var title: String {
        switch self {
        case .goalsAndTasks: "Goals & Tasks"
        case .schedule: "Schedule"
        }
    }
}

public struct PlannerDestination: Equatable, Hashable, Sendable {
    public var tab: PlannerTab
    public var spread: PeriodKey
    public var selectedGoalID: UUID?
    public var scrollAnchor: String?

    public init(
        tab: PlannerTab = .today,
        spread: PeriodKey,
        selectedGoalID: UUID? = nil,
        scrollAnchor: String? = nil
    ) {
        self.tab = tab
        self.spread = spread
        self.selectedGoalID = selectedGoalID
        self.scrollAnchor = scrollAnchor
    }
}

@MainActor
@Observable
public final class PlannerRouter {
    public var selectedTab: PlannerTab
    public var activeSpread: PeriodKey
    public var selectedGoalID: UUID?
    public var selectedTaskID: UUID?
    public var navStack: [PlannerDestination]
    public private(set) var paths: [PlannerTab: [PlannerRoute]]
    public private(set) var presentedSheet: PresentedSheet?
    public var activeEditorID: UUID?
    public var goalEditorDraft: GoalEditorDraft?
    public var scrollAnchors: [PeriodKey: String]
    public var todaySegment: TodaySegment
    public var goalsTimeframe: TimeframeLevel? = nil
    public var goalsTreeScrollAnchor: String? = nil

    public init(
        activeSpread: PeriodKey = .life,
        selectedTab: PlannerTab = .today,
        selectedGoalID: UUID? = nil,
        selectedTaskID: UUID? = nil,
        navStack: [PlannerDestination] = [],
        paths: [PlannerTab: [PlannerRoute]] = [:],
        presentedSheet: PresentedSheet? = nil,
        activeEditorID: UUID? = nil,
        scrollAnchors: [PeriodKey: String] = [:],
        todaySegment: TodaySegment = .goalsAndTasks
    ) {
        self.activeSpread = activeSpread
        self.selectedTab = selectedTab
        self.selectedGoalID = selectedGoalID
        self.selectedTaskID = selectedTaskID
        self.navStack = navStack
        self.paths = paths
        self.presentedSheet = presentedSheet
        self.activeEditorID = activeEditorID
        self.scrollAnchors = scrollAnchors
        self.todaySegment = todaySegment
    }

    public var currentScrollAnchor: String? { scrollAnchors[activeSpread] }

    public func path(for tab: PlannerTab) -> [PlannerRoute] {
        paths[tab] ?? []
    }

    public func setPath(_ path: [PlannerRoute], for tab: PlannerTab) {
        if path.isEmpty { paths.removeValue(forKey: tab) }
        else { paths[tab] = path }
    }

    public func present(_ sheet: PresentedSheet) {
        guard presentedSheet == nil else { return }
        presentedSheet = sheet
    }

    public func dismissSheet() {
        presentedSheet = nil
    }

    public func jump(to period: PeriodKey) {
        activeSpread = period
    }

    public func setScrollAnchor(_ anchor: String?) {
        if let anchor { scrollAnchors[activeSpread] = anchor }
        else { scrollAnchors.removeValue(forKey: activeSpread) }
    }

    public func selectGoal(id: UUID) {
        if selectedGoalID != id { closeGoalEditor() }
        selectedGoalID = id
        setPath([.goalInspector(id)], for: .goals)
    }

    public func openGoalEditor(for goal: Goal, onePane: Bool) {
        selectedGoalID = goal.id
        activeEditorID = goal.id
        if goalEditorDraft?.goalID != goal.id {
            goalEditorDraft = GoalEditorDraft(goal: goal)
        }
        if onePane {
            setPath([.goalInspector(goal.id), .goalEditor(goal.id)], for: .goals)
        }
    }

    public func closeGoalEditor() {
        activeEditorID = nil
        goalEditorDraft = nil
        var path = path(for: .goals)
        if path.last?.isGoalEditor == true {
            path.removeLast()
            setPath(path, for: .goals)
        }
    }

    public func revealCreatedGoal(_ created: Goal, select: Bool) {
        goalsTreeScrollAnchor = created.id.uuidString
        if select { selectGoal(id: created.id) }
    }

    public func openGoal(_ goal: Goal) { openGoal(id: goal.id) }

    public func openGoal(id: UUID) {
        recordReturnContext()
        selectGoal(id: id)
        selectedTab = .goals
    }

    public func showOnSpread(_ goal: Goal) {
        showOnSpread(goalID: goal.id, periodKey: goal.periodKey)
    }

    public func showOnSpread(goalID: UUID, periodKey: PeriodKey) {
        recordReturnContext()
        activeSpread = periodKey
        selectedGoalID = goalID
        selectedTab = .today
    }

    public func back() {
        guard let context = navStack.popLast() else { return }
        selectedTab = context.tab
        activeSpread = context.spread
        selectedGoalID = context.selectedGoalID
        if let anchor = context.scrollAnchor { scrollAnchors[context.spread] = anchor }
        else { scrollAnchors.removeValue(forKey: context.spread) }
    }

    private func recordReturnContext() {
        navStack.append(
            PlannerDestination(
                tab: selectedTab,
                spread: activeSpread,
                selectedGoalID: selectedGoalID,
                scrollAnchor: scrollAnchors[activeSpread]
            )
        )
    }
}
