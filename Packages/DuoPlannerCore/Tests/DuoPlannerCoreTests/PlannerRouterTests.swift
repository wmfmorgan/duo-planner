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
