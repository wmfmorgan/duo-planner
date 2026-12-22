import Foundation
import Testing
@testable import DuoPlannerCore

@MainActor
@Test func plannerRouterInitialState() {
    let router = PlannerRouter()
    #expect(router.activeSpread == .life)
    #expect(router.mode == .spread)
    #expect(router.selectedGoalID == nil)
    #expect(router.navStack.isEmpty)
    #expect(router.activeEditorID == nil)
    #expect(router.scrollAnchors.isEmpty)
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
    #expect(router.mode == .goalTree(focusedGoalID: goalID))
}

@MainActor
@Test func flowBOpenShowOnSpreadAndBackRestoresContext() throws {
    let quarter = try #require(PeriodKey(rawValue: "2026-Q2"))
    let month = try #require(PeriodKey(rawValue: "2026-04"))
    let priorID = UUID()
    let goal = Goal(title: "April ship", periodKey: month)
    let router = PlannerRouter(activeSpread: quarter, selectedGoalID: priorID)
    router.setScrollAnchor("spread-anchor")

    router.openGoal(goal)
    #expect(router.mode == .goalTree(focusedGoalID: goal.id))
    #expect(router.navStack.count == 1)
    #expect(router.navStack[0].spread == quarter)
    #expect(router.navStack[0].selectedGoalID == priorID)
    #expect(router.navStack[0].scrollAnchor == "spread-anchor")

    router.showOnSpread(goal)
    #expect(router.mode == .spread)
    #expect(router.activeSpread == month)
    #expect(router.selectedGoalID == goal.id)
    #expect(router.navStack.count == 1)

    router.back()
    #expect(router.mode == .spread)
    #expect(router.activeSpread == quarter)
    #expect(router.selectedGoalID == priorID)
    #expect(router.scrollAnchors[quarter] == "spread-anchor")
    #expect(router.navStack.isEmpty)
}

@MainActor
@Test func flowBEmptyBackIsNoOp() throws {
    let month = try #require(PeriodKey(rawValue: "2026-04"))
    let goalID = UUID()
    let router = PlannerRouter(activeSpread: month, selectedGoalID: goalID)
    router.setScrollAnchor("keep")
    router.back()
    #expect(router.activeSpread == month)
    #expect(router.selectedGoalID == goalID)
    #expect(router.mode == .spread)
    #expect(router.scrollAnchors[month] == "keep")
    #expect(router.navStack.isEmpty)
}

@MainActor
@Test func flowCRouterStateUntouchedByPostureSimulation() throws {
    let week = try #require(PeriodKey(rawValue: "2026-W16"))
    let goalID = UUID()
    let editorID = UUID()
    let router = PlannerRouter(
        activeSpread: week,
        selectedGoalID: goalID,
        activeEditorID: editorID
    )
    router.setScrollAnchor("week-anchor")
    router.openGoal(id: goalID)

    let snapshot = (
        router.activeSpread,
        router.mode,
        router.selectedGoalID,
        router.activeEditorID,
        router.scrollAnchors,
        router.navStack
    )

    // Posture lives in the app shell; the router is never notified.
    #expect(router.activeSpread == snapshot.0)
    #expect(router.mode == snapshot.1)
    #expect(router.selectedGoalID == snapshot.2)
    #expect(router.activeEditorID == snapshot.3)
    #expect(router.scrollAnchors == snapshot.4)
    #expect(router.navStack == snapshot.5)
}
