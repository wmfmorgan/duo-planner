import SwiftUI
import Testing
import DuoPlannerCore
@testable import DuoPlannerApp

@Test func compactPortraitDerivesFolded() {
    let posture = DisplayPosture.derive(
        size: CGSize(width: 390, height: 844),
        horizontalSizeClass: .compact
    )
    #expect(posture == .folded)
}

@Test func wideGeometryDerivesUnfoldedWithHingeAndPositiveWidths() {
    let posture = DisplayPosture.derive(
        size: CGSize(width: 1024, height: 768),
        horizontalSizeClass: .regular
    )
    guard case .unfolded(let hingeGap, let leftWidth, let rightWidth) = posture else {
        Issue.record("Expected unfolded posture")
        return
    }
    #expect(hingeGap > 0)
    #expect(leftWidth > 0)
    #expect(rightWidth > 0)
    #expect(leftWidth + hingeGap + rightWidth == 1024)
}

@Test func landscapeAspectDerivesUnfoldedEvenWhenCompact() {
    let posture = DisplayPosture.derive(
        size: CGSize(width: 844, height: 390),
        horizontalSizeClass: .compact
    )
    guard case .unfolded(let hingeGap, let leftWidth, let rightWidth) = posture else {
        Issue.record("Expected unfolded posture")
        return
    }
    #expect(hingeGap > 0)
    #expect(leftWidth > 0)
    #expect(rightWidth > 0)
}

@MainActor
@Test func flowCPostureTransitionsLeaveSharedRouterIntact() throws {
    let week = try #require(PeriodKey(rawValue: "2026-W16"))
    let goalID = UUID()
    let taskID = UUID()
    let editorID = UUID()
    let router = PlannerRouter(
        activeSpread: week,
        selectedGoalID: goalID,
        activeEditorID: editorID
    )
    router.setScrollAnchor("week-anchor")
    router.selectedTaskID = taskID
    router.setPath([.goalInspector(goalID)], for: .goals)
    router.setPath([.taskInspector(taskID)], for: .tasks)
    router.present(.rolloverReview)
    router.openGoal(id: goalID)

    let folded = DisplayPosture.derive(
        size: CGSize(width: 390, height: 844),
        horizontalSizeClass: .compact
    )
    #expect(folded == .folded)
    #expect(router.activeSpread == week)
    #expect(router.selectedTab == .goals)
    #expect(router.selectedGoalID == goalID)
    #expect(router.selectedTaskID == taskID)
    #expect(router.path(for: .goals) == [.goalInspector(goalID)])
    #expect(router.path(for: .tasks) == [.taskInspector(taskID)])
    #expect(router.presentedSheet == .rolloverReview)
    #expect(router.activeEditorID == editorID)
    #expect(router.scrollAnchors[week] == "week-anchor")

    let unfolded = DisplayPosture.derive(
        size: CGSize(width: 1024, height: 768),
        horizontalSizeClass: .regular
    )
    guard case .unfolded = unfolded else {
        Issue.record("Expected unfolded posture")
        return
    }
    #expect(router.activeSpread == week)
    #expect(router.selectedTab == .goals)
    #expect(router.selectedGoalID == goalID)
    #expect(router.selectedTaskID == taskID)
    #expect(router.path(for: .goals) == [.goalInspector(goalID)])
    #expect(router.path(for: .tasks) == [.taskInspector(taskID)])
    #expect(router.presentedSheet == .rolloverReview)
    #expect(router.activeEditorID == editorID)
    #expect(router.scrollAnchors[week] == "week-anchor")

    let foldedAgain = DisplayPosture.derive(
        size: CGSize(width: 390, height: 844),
        horizontalSizeClass: .compact
    )
    #expect(foldedAgain == .folded)
    router.back()
    #expect(router.selectedTab == .today)
    #expect(router.activeSpread == week)
    #expect(router.selectedGoalID == goalID)
    #expect(router.selectedTaskID == taskID)
    #expect(router.path(for: .goals) == [.goalInspector(goalID)])
    #expect(router.path(for: .tasks) == [.taskInspector(taskID)])
    #expect(router.presentedSheet == .rolloverReview)
    #expect(router.activeEditorID == editorID)
    #expect(router.scrollAnchors[week] == "week-anchor")
    #expect(router.navStack.isEmpty)
}

#if DEBUG
@Test func debugOverrideForcesFoldedAndUnfolded() {
    let size = CGSize(width: 1024, height: 768)
    #expect(DisplayPosture.derive(size: size, horizontalSizeClass: .regular, override: .folded) == .folded)

    let unfolded = DisplayPosture.derive(
        size: CGSize(width: 390, height: 844),
        horizontalSizeClass: .compact,
        override: .unfolded
    )
    guard case .unfolded(let hingeGap, let leftWidth, let rightWidth) = unfolded else {
        Issue.record("Expected debug unfold override")
        return
    }
    #expect(hingeGap > 0)
    #expect(leftWidth > 0)
    #expect(rightWidth > 0)
}
#endif
