import SwiftUI
import Testing
import DuoPlannerCore
@testable import DuoPlannerApp

private func bounds(width: CGFloat, height: CGFloat) -> CGRect {
    CGRect(origin: .zero, size: CGSize(width: width, height: height))
}

private func unfolded(_ posture: DisplayPosture) -> SpreadLayout? {
    guard case .unfolded(let layout) = posture else { return nil }
    return layout
}

@Test func compactPortraitDerivesFolded() {
    let posture = DisplayPosture.derive(
        contentBounds: bounds(width: 390, height: 844),
        horizontalSizeClass: .compact,
        division: nil
    )
    #expect(posture == .folded)
}

@Test func compactLandscapeDerivesFolded() {
    let posture = DisplayPosture.derive(
        contentBounds: bounds(width: 844, height: 390),
        horizontalSizeClass: .compact,
        division: nil
    )
    #expect(posture == .folded)
}

@Test func regularPortraitDerivesTwoPanes() {
    let posture = DisplayPosture.derive(
        contentBounds: bounds(width: 768, height: 1024),
        horizontalSizeClass: .regular,
        division: nil
    )
    let layout = unfolded(posture)
    #expect(layout != nil)
    #expect(layout?.axis == .sideBySide)
    #expect((layout?.first.width ?? 0) > 0)
    #expect((layout?.second.width ?? 0) > 0)
}

@Test func wideGeometryDerivesUnfoldedWithHingeAndPositiveWidths() {
    let content = bounds(width: 1024, height: 768)
    let posture = DisplayPosture.derive(
        contentBounds: content,
        horizontalSizeClass: .regular,
        division: nil
    )
    guard let layout = unfolded(posture) else {
        Issue.record("Expected unfolded posture")
        return
    }
    #expect(layout.gutter.width == 24)
    #expect(layout.first.width > 0)
    #expect(layout.second.width > 0)
    #expect(layout.first.width + layout.gutter.width + layout.second.width == content.width)
}

@Test func flatSplitIsFiftyFiftyWith24ptGutterAfterAsymmetricInsets() {
    // Remaining content after a 80pt leading inset and a 20pt trailing inset.
    let content = bounds(width: 700, height: 600)
    let layout = DisplayPosture.spreadLayout(contentBounds: content, division: nil)
    #expect(layout.axis == .sideBySide)
    #expect(layout.gutter.width == 24)
    #expect(layout.first.width == layout.second.width)
    #expect(layout.gutter.midX == content.midX)
    #expect(layout.first.width + layout.gutter.width + layout.second.width == content.width)
}

@Test func verticalDivisionNarrowerThan24ptKeeps24ptGutterCentredOnFrame() {
    let content = bounds(width: 900, height: 600)
    let division = CGRect(x: 300, y: 0, width: 12, height: 600)
    let layout = DisplayPosture.spreadLayout(contentBounds: content, division: division)
    #expect(layout.axis == .sideBySide)
    #expect(layout.gutter.width == 24)
    #expect(layout.gutter.midX == division.midX)
    #expect(layout.first.width != layout.second.width)
    #expect(layout.first.maxX == layout.gutter.minX)
    #expect(layout.second.minX == layout.gutter.maxX)
}

@Test func verticalDivisionWiderThan24ptUsesFrameWidth() {
    let content = bounds(width: 900, height: 600)
    let division = CGRect(x: 280, y: 0, width: 40, height: 600)
    let layout = DisplayPosture.spreadLayout(contentBounds: content, division: division)
    #expect(layout.axis == .sideBySide)
    #expect(layout.gutter.width == 40)
    #expect(layout.gutter.midX == division.midX)
    #expect(layout.first.width == 280)
    #expect(layout.second.width == 900 - 320)
}

@Test func horizontalDivisionStacksPanesWithGutterAtLeast24pt() {
    let content = bounds(width: 700, height: 900)
    let narrow = CGRect(x: 0, y: 400, width: 700, height: 12)
    let narrowLayout = DisplayPosture.spreadLayout(contentBounds: content, division: narrow)
    #expect(narrowLayout.axis == .stacked)
    #expect(narrowLayout.gutter.height == 24)
    #expect(narrowLayout.gutter.midY == narrow.midY)
    #expect(narrowLayout.first.height != narrowLayout.second.height)

    let wide = CGRect(x: 0, y: 380, width: 700, height: 40)
    let wideLayout = DisplayPosture.spreadLayout(contentBounds: content, division: wide)
    #expect(wideLayout.axis == .stacked)
    #expect(wideLayout.gutter.height == 40)
    #expect(wideLayout.gutter.midY == wide.midY)
}

@Test func squareDivisionUsesHorizontalStackedLayout() {
    let content = bounds(width: 800, height: 800)
    let division = CGRect(x: 388, y: 388, width: 24, height: 24)
    let layout = DisplayPosture.spreadLayout(contentBounds: content, division: division)
    #expect(layout.axis == .stacked)
}

@Test func olderIOSFallbackUsesFlatFiftyFifty() {
    let content = bounds(width: 951, height: 669)
    let posture = DisplayPosture.derive(
        contentBounds: content,
        horizontalSizeClass: .regular,
        division: nil
    )
    guard let layout = unfolded(posture) else {
        Issue.record("Expected flat unfolded posture")
        return
    }
    #expect(layout.gutter.width == 24)
    #expect(layout.first.width == layout.second.width)
    #expect(layout.gutter.midX == content.midX)
}

@Test func divisionCrossingContentEdgeFallsBackToFlat() {
    let content = bounds(width: 800, height: 600)
    let division = CGRect(x: -10, y: 0, width: 40, height: 600)
    let flat = DisplayPosture.spreadLayout(contentBounds: content, division: nil)
    #expect(DisplayPosture.spreadLayout(contentBounds: content, division: division) == flat)
}

@Test func flatLayoutAtZeroBoundsKeepsRectsInsideAndPaneWidthsNonNegative() {
    let layout = DisplayPosture.spreadLayout(contentBounds: .zero, division: nil)
    #expect(layout.first.width >= 0)
    #expect(layout.second.width >= 0)
    #expect(layout.gutter.width >= 0)
    #expect(CGRect.zero.contains(layout.first) || layout.first.isEmpty)
    #expect(layout.gutter.minX >= 0)
    #expect(layout.gutter.maxX <= 0)
    #expect(layout.second.maxX <= 0)
}

@Test func divisionLeavingNoPaneSpaceFallsBackToFlat() {
    let content = bounds(width: 800, height: 600)
    let edge = CGRect(x: 0, y: 0, width: 20, height: 600)
    let missed = CGRect(x: 900, y: 0, width: 20, height: 600)
    let flat = DisplayPosture.spreadLayout(contentBounds: content, division: nil)
    #expect(DisplayPosture.spreadLayout(contentBounds: content, division: edge) == flat)
    #expect(DisplayPosture.spreadLayout(contentBounds: content, division: missed) == flat)
}

@Test func rtlMirroredVerticalDivisionKeepsGutterOnMirroredFrame() {
    let content = bounds(width: 900, height: 600)
    let ltr = CGRect(x: 300, y: 0, width: 40, height: 600)
    let mirrored = CGRect(
        x: content.maxX - ltr.maxX,
        y: ltr.minY,
        width: ltr.width,
        height: ltr.height
    )
    let layout = DisplayPosture.spreadLayout(contentBounds: content, division: mirrored)
    #expect(layout.gutter.midX == mirrored.midX)
    #expect(layout.first.maxX == layout.gutter.minX)
    #expect(layout.second.minX == layout.gutter.maxX)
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
        contentBounds: bounds(width: 390, height: 844),
        horizontalSizeClass: .compact,
        division: nil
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
        contentBounds: bounds(width: 1024, height: 768),
        horizontalSizeClass: .regular,
        division: CGRect(x: 400, y: 0, width: 30, height: 768)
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
        contentBounds: bounds(width: 390, height: 844),
        horizontalSizeClass: .compact,
        division: nil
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
    let content = bounds(width: 1024, height: 768)
    #expect(
        DisplayPosture.derive(
            contentBounds: content,
            horizontalSizeClass: .regular,
            division: nil,
            override: .folded
        ) == .folded
    )

    let unfoldedPosture = DisplayPosture.derive(
        contentBounds: bounds(width: 390, height: 844),
        horizontalSizeClass: .compact,
        division: nil,
        override: .unfolded
    )
    guard case .unfolded(let layout) = unfoldedPosture else {
        Issue.record("Expected debug unfold override")
        return
    }
    #expect(layout.gutter.width == 24)
    #expect(layout.first.width > 0)
    #expect(layout.second.width > 0)
}

@Test func debugSimulatedVerticalAndHorizontalFoldsProduceMatchingLayouts() {
    let content = bounds(width: 951, height: 669)
    let vertical = DisplayPosture.derive(
        contentBounds: content,
        horizontalSizeClass: .compact,
        division: nil,
        override: .verticalDivision
    )
    guard case .unfolded(let verticalLayout) = vertical else {
        Issue.record("Expected simulated vertical fold")
        return
    }
    #expect(verticalLayout.axis == .sideBySide)
    #expect(verticalLayout.first.width != verticalLayout.second.width)

    let horizontal = DisplayPosture.derive(
        contentBounds: bounds(width: 669, height: 951),
        horizontalSizeClass: .compact,
        division: nil,
        override: .horizontalDivision
    )
    guard case .unfolded(let horizontalLayout) = horizontal else {
        Issue.record("Expected simulated horizontal fold")
        return
    }
    #expect(horizontalLayout.axis == .stacked)
    #expect(horizontalLayout.first.height != horizontalLayout.second.height)
}
#endif
