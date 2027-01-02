import Foundation
import Testing
@testable import DuoPlannerCore

@MainActor
@Test func plannerRouterInitialState() {
    let router = PlannerRouter()
    #expect(router.activeSpread == .life)
    #expect(router.selectedTab == .today)
    #expect(router.selectedGoalID == nil)
    #expect(router.selectedTaskID == nil)
    #expect(router.navStack.isEmpty)
    #expect(router.activeEditorID == nil)
    #expect(router.scrollAnchors.isEmpty)
    #expect(router.presentedSheet == nil)
    #expect(router.todaySegment == .goalsAndTasks)
    #expect(router.goalsTimeframe == nil)
    #expect(router.goalsTreeScrollAnchor == nil)
    for tab in PlannerTab.allCases {
        #expect(router.path(for: tab).isEmpty)
    }
}

@MainActor
@Test func goalsTimeframeAndTreeScrollSurviveTabSwitches() {
    let router = PlannerRouter()
    let goalID = UUID()
    router.goalsTimeframe = .quarter
    router.goalsTreeScrollAnchor = goalID.uuidString
    router.selectedGoalID = goalID
    router.selectedTab = .today
    router.selectedTab = .goals
    #expect(router.goalsTimeframe == .quarter)
    #expect(router.goalsTreeScrollAnchor == goalID.uuidString)
    #expect(router.selectedGoalID == goalID)
}

@MainActor
@Test func todaySegmentDefaultsAndSurvivesTabSwitches() {
    let router = PlannerRouter()
    #expect(router.todaySegment == .goalsAndTasks)
    #expect(TodaySegment.allCases.map(\.title) == ["Goals & Tasks", "Schedule"])
    router.todaySegment = .schedule
    router.selectedTab = .goals
    router.selectedTab = .today
    #expect(router.todaySegment == .schedule)
    let startedOnSchedule = PlannerRouter(todaySegment: .schedule)
    #expect(startedOnSchedule.todaySegment == .schedule)
}

@Test func plannerTabOrderTitlesAndSymbolsAreLocked() {
    #expect(PlannerTab.allCases == [.today, .goals, .tasks, .vision])
    #expect(PlannerTab.allCases.map(\.title) == ["Today", "Goals", "Tasks", "Vision"])
    #expect(PlannerTab.today.symbolName == "calendar.day.timeline.left")
    #expect(PlannerTab.goals.symbolName == "list.bullet.indent")
    #expect(PlannerTab.tasks.symbolName == "checkmark.square")
    #expect(PlannerTab.vision.symbolName == "sparkles")
}

@MainActor
@Test func tabPathsStayIndependent() {
    let router = PlannerRouter()
    let goalID = UUID()
    let taskID = UUID()
    router.setPath([.goalInspector(goalID)], for: .goals)
    router.setPath([.taskInspector(taskID)], for: .tasks)

    #expect(router.path(for: .goals) == [.goalInspector(goalID)])
    #expect(router.path(for: .tasks) == [.taskInspector(taskID)])
    #expect(router.path(for: .today).isEmpty)
    #expect(router.path(for: .vision).isEmpty)

    router.setPath([], for: .goals)
    #expect(router.path(for: .goals).isEmpty)
    #expect(router.path(for: .tasks) == [.taskInspector(taskID)])
}

@MainActor
@Test func sheetCanBePresentedAgainAfterDismissal() {
    let router = PlannerRouter()
    router.present(.rolloverReview)
    #expect(router.presentedSheet == .rolloverReview)

    router.dismissSheet()
    #expect(router.presentedSheet == nil)

    router.present(.rolloverReview)
    #expect(router.presentedSheet == .rolloverReview)
}

@MainActor
@Test func openGoalThenShowOnSpreadBackTwiceRestoresFullStack() throws {
    let quarter = try #require(PeriodKey(rawValue: "2026-Q2"))
    let month = try #require(PeriodKey(rawValue: "2026-04"))
    let priorID = UUID()
    let openedID = UUID()
    let spreadGoal = Goal(id: openedID, title: "Opened", periodKey: month)
    let router = PlannerRouter(activeSpread: quarter, selectedGoalID: priorID)
    router.setScrollAnchor("origin-anchor")

    router.openGoal(id: openedID)
    router.showOnSpread(spreadGoal)

    router.back()
    #expect(router.selectedTab == .goals)
    #expect(router.selectedGoalID == openedID)
    #expect(router.activeSpread == quarter)
    #expect(router.navStack.count == 1)

    router.back()
    #expect(router.selectedTab == .today)
    #expect(router.activeSpread == quarter)
    #expect(router.selectedGoalID == priorID)
    #expect(router.scrollAnchors[quarter] == "origin-anchor")
    #expect(router.navStack.isEmpty)
}

@MainActor
@Test func flowAJumpPreservesNavStack() throws {
    let quarter = try #require(PeriodKey(rawValue: "2026-Q2"))
    let month = try #require(PeriodKey(rawValue: "2026-04"))
    let goalID = UUID()
    let router = PlannerRouter(activeSpread: quarter, selectedGoalID: goalID)
    router.setScrollAnchor("q2-row")
    router.openGoal(id: goalID)
    let stack = router.navStack

    router.jump(to: month)

    #expect(router.activeSpread == month)
    #expect(router.navStack == stack)
    #expect(router.selectedTab == .goals)
}

@MainActor
@Test func openGoalThenBackRestoresTabSpreadGoalAndAnchor() throws {
    let quarter = try #require(PeriodKey(rawValue: "2026-Q2"))
    let priorID = UUID()
    let openedID = UUID()
    let router = PlannerRouter(activeSpread: quarter, selectedTab: .tasks, selectedGoalID: priorID)
    router.setScrollAnchor("spread-anchor")
    router.setPath([.taskInspector(UUID())], for: .tasks)

    router.openGoal(id: openedID)
    #expect(router.selectedTab == .goals)
    #expect(router.selectedGoalID == openedID)
    #expect(router.navStack.count == 1)
    #expect(router.navStack[0].tab == .tasks)
    #expect(router.navStack[0].spread == quarter)
    #expect(router.navStack[0].selectedGoalID == priorID)
    #expect(router.navStack[0].scrollAnchor == "spread-anchor")
    #expect(router.path(for: .tasks).count == 1)
    #expect(router.path(for: .goals) == [.goalInspector(openedID)])

    router.back()
    #expect(router.selectedTab == .tasks)
    #expect(router.activeSpread == quarter)
    #expect(router.selectedGoalID == priorID)
    #expect(router.scrollAnchors[quarter] == "spread-anchor")
    #expect(router.navStack.isEmpty)
    #expect(router.path(for: .tasks).count == 1)
}

@MainActor
@Test func showOnSpreadThenBackRestoresTabSpreadGoalAndAnchor() throws {
    let quarter = try #require(PeriodKey(rawValue: "2026-Q2"))
    let month = try #require(PeriodKey(rawValue: "2026-04"))
    let week = try #require(PeriodKey(rawValue: "2026-W16"))
    let priorID = UUID()
    let goal = Goal(title: "April ship", periodKey: month)
    let weekGoal = Goal(title: "Week ship", periodKey: week)
    let router = PlannerRouter(activeSpread: quarter, selectedTab: .goals, selectedGoalID: priorID)
    router.setScrollAnchor("tree-anchor")
    router.setPath([.goalInspector(priorID)], for: .goals)

    router.showOnSpread(goal)
    #expect(router.selectedTab == .today)
    #expect(router.activeSpread == month)
    #expect(router.selectedGoalID == goal.id)
    #expect(router.navStack.count == 1)
    #expect(router.navStack[0].tab == .goals)
    #expect(router.navStack[0].spread == quarter)
    #expect(router.navStack[0].selectedGoalID == priorID)
    #expect(router.navStack[0].scrollAnchor == "tree-anchor")
    #expect(router.path(for: .goals) == [.goalInspector(priorID)])

    router.back()
    #expect(router.selectedTab == .goals)
    #expect(router.activeSpread == quarter)
    #expect(router.selectedGoalID == priorID)
    #expect(router.scrollAnchors[quarter] == "tree-anchor")
    #expect(router.navStack.isEmpty)

    router.showOnSpread(weekGoal)
    #expect(router.selectedTab == .today)
    #expect(router.activeSpread == week)
    router.back()
    #expect(router.selectedTab == .goals)
    #expect(router.activeSpread == quarter)
}

@MainActor
@Test func openAndCloseGoalEditorKeepsDraftUntilClose() throws {
    let day = try #require(PeriodKey(rawValue: "2027-03-10"))
    let goal = Goal(title: "Seed Day", periodKey: day)
    let router = PlannerRouter(activeSpread: day, selectedTab: .goals)
    router.selectGoal(id: goal.id)
    router.openGoalEditor(for: goal, onePane: true)
    #expect(router.activeEditorID == goal.id)
    #expect(router.goalEditorDraft?.title == "Seed Day")
    #expect(router.path(for: .goals) == [.goalInspector(goal.id), .goalEditor(goal.id)])
    #expect(PlannerRoute.goalEditor(goal.id).isGoalEditor)
    #expect(!PlannerRoute.goalInspector(goal.id).isGoalEditor)
    router.goalEditorDraft?.title = "Draft Title"
    router.openGoalEditor(for: goal, onePane: false)
    #expect(router.goalEditorDraft?.title == "Draft Title")
    router.closeGoalEditor()
    #expect(router.activeEditorID == nil)
    #expect(router.goalEditorDraft == nil)
    #expect(router.path(for: .goals) == [.goalInspector(goal.id)])
    router.openGoalEditor(for: goal, onePane: false)
    router.selectGoal(id: goal.id)
    #expect(router.activeEditorID == goal.id)
    let other = UUID()
    router.selectGoal(id: other)
    #expect(router.activeEditorID == nil)
}

@MainActor
@Test func openGoalKeepsEditorWhenReselectingTheSameGoal() {
    let goalID = UUID()
    let editorID = UUID()
    let router = PlannerRouter(selectedTab: .today, selectedGoalID: goalID, activeEditorID: editorID)
    router.openGoal(id: goalID)
    #expect(router.selectedGoalID == goalID)
    #expect(router.activeEditorID == editorID)
}

@MainActor
@Test func selectGoalSetsSelectionAndSingleDepthInspectorPath() {
    let router = PlannerRouter(selectedTab: .goals)
    let first = UUID()
    let second = UUID()
    router.selectGoal(id: first)
    #expect(router.selectedGoalID == first)
    #expect(router.path(for: .goals) == [.goalInspector(first)])
    router.selectGoal(id: second)
    #expect(router.selectedGoalID == second)
    #expect(router.path(for: .goals) == [.goalInspector(second)])
    router.setPath([], for: .goals)
    #expect(router.path(for: .goals).isEmpty)
    #expect(router.selectedGoalID == second)
    router.selectedTab = .today
    router.selectedTab = .goals
    #expect(router.selectedGoalID == second)
    #expect(router.path(for: .goals).isEmpty)
}

@MainActor
@Test func openGoalPushesInspectorPathAndKeepsItAcrossTabSwitches() {
    let router = PlannerRouter()
    let goalID = UUID()
    router.openGoal(id: goalID)
    #expect(router.selectedTab == .goals)
    #expect(router.selectedGoalID == goalID)
    #expect(router.path(for: .goals) == [.goalInspector(goalID)])
    router.selectedTab = .today
    #expect(router.selectedGoalID == goalID)
    #expect(router.path(for: .goals) == [.goalInspector(goalID)])
}

@MainActor
@Test func flowBEmptyBackIsNoOp() throws {
    let month = try #require(PeriodKey(rawValue: "2026-04"))
    let goalID = UUID()
    let router = PlannerRouter(activeSpread: month, selectedGoalID: goalID)
    router.setScrollAnchor("keep")
    router.back()
    #expect(router.activeSpread == month)
    #expect(router.selectedTab == .today)
    #expect(router.selectedGoalID == goalID)
    #expect(router.scrollAnchors[month] == "keep")
    #expect(router.navStack.isEmpty)
}
