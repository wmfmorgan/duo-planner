import SwiftUI
import Testing
import UIKit
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
@Suite(.serialized)
struct TodayHeaderTests {
    @Test func todayCanvasPaintsWindowEdgesAndStripsBesideTabBars() async throws {
        let shell = try HostedShell()
        defer { shell.close() }
        #expect(await shell.waitForSelectedTab(.today))

        let portrait = try await rotateScene(shell, to: .portrait, landscape: false)
        #expect(portrait)
        try assertCanvasEdgesAndBarStrip(shell)

        let landscape = try await rotateScene(shell, to: .landscape, landscape: true)
        #expect(landscape)
        try assertCanvasEdgesAndBarStrip(shell)
    }

    @Test func todayTwoPaneMarginsAre24OutsideAnd16AtTheGutter() async throws {
        let sideBySide = try HostedShell(
            horizontalSizeClass: .regular,
            postureOverride: .unfolded
        )
        defer { sideBySide.close() }
        #expect(await sideBySide.waitForSelectedTab(.today))
        let landscape = try await rotateScene(sideBySide, to: .landscape, landscape: true)
        #expect(landscape)
        try assertSideBySideMargins(sideBySide, outer: 24, gutter: 16)

        let stacked = try HostedShell(
            horizontalSizeClass: .regular,
            postureOverride: .horizontalDivision
        )
        defer { stacked.close() }
        #expect(await stacked.waitForSelectedTab(.today))
        let portrait = try await rotateScene(stacked, to: .portrait, landscape: false)
        #expect(portrait)
        try assertStackedMargins(stacked, horizontal: 24, gutter: 16)
    }

    @Test func todayOnePaneMarginsAre20pt() async throws {
        let shell = try HostedShell(
            horizontalSizeClass: .compact,
            postureOverride: .folded
        )
        defer { shell.close() }
        #expect(await shell.waitForSelectedTab(.today))
        let stable = try await waitForStableWindowSnapshot(shell)
        #expect(stable)
        let content = try #require(uiViewFrame(identifier: "today-first-pane-content", in: shell.window))
        let safe = try #require(shell.tabContentSafeRect())
        let leading = content.minX - safe.minX
        let trailing = safe.maxX - content.maxX
        let leadingDelta = abs(leading - 20)
        let trailingDelta = abs(trailing - 20)
        #expect(leadingDelta <= 1)
        #expect(trailingDelta <= 1)
    }

    @Test func todayTitleIsLargeTitleInTwoPanesAndTitleInOnePane() async throws {
        let twoPane = try HostedShell(
            horizontalSizeClass: .regular,
            postureOverride: .unfolded,
            dynamicTypeSize: .large
        )
        defer { twoPane.close() }
        #expect(await twoPane.waitForSelectedTab(.today))
        let twoPaneStable = try await waitForStableWindowSnapshot(twoPane)
        #expect(twoPaneStable)
        let twoPaneTitle = try #require(uiViewFrame(identifier: "today-title", in: twoPane.window))

        let onePane = try HostedShell(
            horizontalSizeClass: .compact,
            postureOverride: .folded,
            dynamicTypeSize: .large
        )
        defer { onePane.close() }
        #expect(await onePane.waitForSelectedTab(.today))
        let onePaneStable = try await waitForStableWindowSnapshot(onePane)
        #expect(onePaneStable)
        let onePaneTitle = try #require(uiViewFrame(identifier: "today-title", in: onePane.window))

        let largeTitleSize = UIFont.preferredFont(forTextStyle: .largeTitle).pointSize
        let titleSize = UIFont.preferredFont(forTextStyle: .title1).pointSize
        #expect(largeTitleSize == 34)
        #expect(titleSize == 28)
        #expect(twoPaneTitle.height > onePaneTitle.height)
    }

    @Test func todayGutterTopMeetsHeaderBottomOnFlatAndVerticalFold() async throws {
        try await assertGutterTopMeetsHeader(override: .unfolded)
        try await assertGutterTopMeetsHeader(override: .verticalDivision)
    }

    @Test func todaySideBySideGutterReachesWindowBottom() async throws {
        let shell = try HostedShell(
            horizontalSizeClass: .regular,
            postureOverride: .unfolded
        )
        defer { shell.close() }
        #expect(await shell.waitForSelectedTab(.today))
        let landscape = try await rotateScene(shell, to: .landscape, landscape: true)
        #expect(landscape)
        let snapshot = try shell.windowSnapshot()
        let safe = try #require(shell.tabContentSafeRect())
        let match = try findGutterBand(in: snapshot, safeRect: safe, axis: .sideBySide)
        let band = try #require(match)
        let bottomY = shell.window.bounds.maxY - 1
        let rgb = try pixelRGB(in: snapshot, at: CGPoint(x: band.center, y: bottomY))
        let fill = rgbMatches(rgb, gutterFillRGB, tolerance: gutterPixelTolerance)
        let crease = rgbMatches(rgb, gutterCreaseRGB, tolerance: gutterPixelTolerance)
        #expect(fill || crease)
    }

    @Test func todayHorizontalFoldKeepsGutterOnDivisionAndHeaderInUpperPane() async throws {
        let shell = try HostedShell(
            horizontalSizeClass: .regular,
            postureOverride: .horizontalDivision
        )
        defer { shell.close() }
        #expect(await shell.waitForSelectedTab(.today))
        let portrait = try await rotateScene(shell, to: .portrait, landscape: false)
        #expect(portrait)
        let snapshot = try shell.windowSnapshot()
        let safe = try #require(shell.tabContentSafeRect())
        let match = try findGutterBand(in: snapshot, safeRect: safe, axis: .stacked)
        let band = try #require(match)
        let expectedCenter = safe.minY + safe.height * 0.4
        let centerDelta = abs(band.center - expectedCenter)
        #expect(centerDelta <= 1)
        let header = try #require(uiViewFrame(identifier: "today-header", in: shell.window))
        let headerClearOfGutter = header.maxY <= band.start + 1
        #expect(headerClearOfGutter)
        let title = try #require(uiViewFrame(identifier: "today-title", in: shell.window))
        let date = try #require(uiViewFrame(identifier: "today-date", in: shell.window))
        let titleClear = title.maxY <= band.start + 1
        let dateClear = date.maxY <= band.start + 1
        #expect(titleClear)
        #expect(dateClear)
        let expectedWidth = max(24, safe.height * 0.03)
        let widthDelta = abs(band.width - expectedWidth)
        #expect(widthDelta <= 1)
    }

    @Test func todayHeaderTextStaysInFirstPaneAtLargeAndAccessibility3() async throws {
        try await assertHeaderTextFits(typeSize: .large)
        try await assertHeaderTextFits(typeSize: .accessibility3)
        try await assertHeaderTextFitsVerticalFold(typeSize: .large)
        try await assertHeaderTextFitsVerticalFold(typeSize: .accessibility3)
    }

    @Test func todayHeaderFitsAtAccessibility3On390ptWidth() async throws {
        let scene = try activeScene()
        let height = scene.coordinateSpace.bounds.height
        let large = try HostedShell(
            size: CGSize(width: 390, height: height),
            horizontalSizeClass: .compact,
            postureOverride: .folded,
            dynamicTypeSize: .large
        )
        defer { large.close() }
        #expect(await large.waitForSelectedTab(.today))
        let largeStable = try await waitForStableWindowSnapshot(large)
        #expect(largeStable)
        let largeTitle = try #require(uiViewFrame(identifier: "today-title", in: large.window))
        let largeDate = try #require(uiViewFrame(identifier: "today-date", in: large.window))

        let accessibility = try HostedShell(
            size: CGSize(width: 390, height: height),
            horizontalSizeClass: .compact,
            postureOverride: .folded,
            dynamicTypeSize: .accessibility3
        )
        defer { accessibility.close() }
        #expect(await accessibility.waitForSelectedTab(.today))
        let accessibilityStable = try await waitForStableWindowSnapshot(accessibility)
        #expect(accessibilityStable)
        let title = try #require(uiViewFrame(identifier: "today-title", in: accessibility.window))
        let date = try #require(uiViewFrame(identifier: "today-date", in: accessibility.window))
        let bounds = accessibility.window.bounds
        #expect(bounds.contains(title))
        #expect(bounds.contains(date))
        #expect(title.height > largeTitle.height)
        #expect(date.height >= largeDate.height)
        let titleLimit = bounds.maxX - 20 + 1
        let dateLimit = bounds.maxX - 20 + 1
        #expect(title.maxX <= titleLimit)
        #expect(date.maxX <= dateLimit)
    }

    @Test func todayHeaderSitsInFirstPaneOnTheRightWhenRightToLeft() async throws {
        let shell = try HostedShell(
            horizontalSizeClass: .regular,
            postureOverride: .unfolded,
            layoutDirection: .rightToLeft
        )
        defer { shell.close() }
        #expect(await shell.waitForSelectedTab(.today))
        let landscape = try await rotateScene(shell, to: .landscape, landscape: true)
        #expect(landscape)
        let first = try #require(uiViewFrame(identifier: "spread-first", in: shell.window))
        let second = try #require(uiViewFrame(identifier: "spread-second", in: shell.window))
        let firstOnRight = first.minX > second.maxX - 1
        #expect(firstOnRight)
        let header = try #require(uiViewFrame(identifier: "today-header", in: shell.window))
        let title = try #require(uiViewFrame(identifier: "today-title", in: shell.window))
        let headerInFirst = header.minX >= first.minX - 1 && header.maxX <= first.maxX + 1
        let titleInFirst = title.minX >= first.minX - 1 && title.maxX <= first.maxX + 1
        #expect(headerInFirst)
        #expect(titleInFirst)
    }
}

@MainActor
private func assertCanvasEdgesAndBarStrip(_ shell: HostedShell) throws {
    let snapshot = try shell.windowSnapshot()
    let bounds = shell.window.bounds
    let corners = [
        CGPoint(x: bounds.minX + 1, y: bounds.minY + 1),
        CGPoint(x: bounds.maxX - 2, y: bounds.minY + 1),
        CGPoint(x: bounds.minX + 1, y: bounds.maxY - 2),
        CGPoint(x: bounds.maxX - 2, y: bounds.maxY - 2),
    ]
    for point in corners {
        let rgb = try pixelRGB(in: snapshot, at: point)
        #expect(rgbMatches(rgb, canvasRGB, tolerance: canvasPixelTolerance))
    }
    let status = CGPoint(x: bounds.midX, y: bounds.minY + 1)
    let statusRGB = try pixelRGB(in: snapshot, at: status)
    #expect(rgbMatches(statusRGB, canvasRGB, tolerance: canvasPixelTolerance))

    let safe = try #require(shell.tabContentSafeRect())
    let bar = try #require(shell.tabBarFrame())
    let vertical = bar.height > bar.width
    let stripPoint: CGPoint
    if vertical {
        let barOnLeft = bar.midX < bounds.midX
        let x = barOnLeft ? bounds.minX + 1 : bounds.maxX - 2
        stripPoint = CGPoint(x: x, y: safe.midY)
    } else {
        stripPoint = CGPoint(x: bounds.minX + 1, y: bounds.maxY - 2)
    }
    let stripRGB = try pixelRGB(in: snapshot, at: stripPoint)
    #expect(rgbMatches(stripRGB, canvasRGB, tolerance: canvasPixelTolerance))
}

@MainActor
private func assertSideBySideMargins(_ shell: HostedShell, outer: CGFloat, gutter: CGFloat) throws {
    let firstPane = try #require(uiViewFrame(identifier: "spread-first", in: shell.window))
    let secondPane = try #require(uiViewFrame(identifier: "spread-second", in: shell.window))
    let first = try #require(uiViewFrame(identifier: "today-first-pane-content", in: shell.window))
    let second = try #require(uiViewFrame(identifier: "today-second-pane-content", in: shell.window))
    let firstLeadingDelta = abs((first.minX - firstPane.minX) - outer)
    let firstTrailingDelta = abs((firstPane.maxX - first.maxX) - gutter)
    let secondLeadingDelta = abs((second.minX - secondPane.minX) - gutter)
    let secondTrailingDelta = abs((secondPane.maxX - second.maxX) - outer)
    #expect(firstLeadingDelta <= 1)
    #expect(firstTrailingDelta <= 1)
    #expect(secondLeadingDelta <= 1)
    #expect(secondTrailingDelta <= 1)
}

@MainActor
private func assertStackedMargins(_ shell: HostedShell, horizontal: CGFloat, gutter: CGFloat) throws {
    let firstPane = try #require(uiViewFrame(identifier: "spread-first", in: shell.window))
    let secondPane = try #require(uiViewFrame(identifier: "spread-second", in: shell.window))
    let first = try #require(uiViewFrame(identifier: "today-first-pane-content", in: shell.window))
    let second = try #require(uiViewFrame(identifier: "today-second-pane-content", in: shell.window))
    let firstLeadingDelta = abs((first.minX - firstPane.minX) - horizontal)
    let firstTrailingDelta = abs((firstPane.maxX - first.maxX) - horizontal)
    let secondLeadingDelta = abs((second.minX - secondPane.minX) - horizontal)
    let secondTrailingDelta = abs((secondPane.maxX - second.maxX) - horizontal)
    let firstBottomDelta = abs((firstPane.maxY - first.maxY) - gutter)
    let secondTopDelta = abs((second.minY - secondPane.minY) - gutter)
    #expect(firstLeadingDelta <= 1)
    #expect(firstTrailingDelta <= 1)
    #expect(secondLeadingDelta <= 1)
    #expect(secondTrailingDelta <= 1)
    #expect(firstBottomDelta <= 1)
    #expect(secondTopDelta <= 1)
}

@MainActor
private func assertGutterTopMeetsHeader(override: DisplayPostureOverride) async throws {
    let shell = try HostedShell(
        horizontalSizeClass: .regular,
        postureOverride: override
    )
    defer { shell.close() }
    #expect(await shell.waitForSelectedTab(.today))
    let landscape = try await rotateScene(shell, to: .landscape, landscape: true)
    #expect(landscape)
    let snapshot = try shell.windowSnapshot()
    let safe = try #require(shell.tabContentSafeRect())
    let match = try findGutterBand(in: snapshot, safeRect: safe, axis: .sideBySide)
    let band = try #require(match)
    let gutterTopMatch = try findSideBySideGutterTop(
        in: snapshot,
        gutterX: band.center,
        searchRect: shell.window.bounds
    )
    let gutterTop = try #require(gutterTopMatch)
    let header = try #require(uiViewFrame(identifier: "today-header", in: shell.window))
    let delta = abs(gutterTop - header.maxY)
    #expect(delta <= 1)
}

@MainActor
private func assertHeaderTextFits(typeSize: DynamicTypeSize) async throws {
    let shell = try HostedShell(
        horizontalSizeClass: .regular,
        postureOverride: .unfolded,
        dynamicTypeSize: typeSize
    )
    defer { shell.close() }
    #expect(await shell.waitForSelectedTab(.today))
    let landscape = try await rotateScene(shell, to: .landscape, landscape: true)
    #expect(landscape)
    try assertTitleAndDateStayInFirstPane(shell)
}

@MainActor
private func assertHeaderTextFitsVerticalFold(typeSize: DynamicTypeSize) async throws {
    let shell = try HostedShell(
        horizontalSizeClass: .regular,
        postureOverride: .verticalDivision,
        dynamicTypeSize: typeSize
    )
    defer { shell.close() }
    #expect(await shell.waitForSelectedTab(.today))
    let landscape = try await rotateScene(shell, to: .landscape, landscape: true)
    #expect(landscape)
    try assertTitleAndDateStayInFirstPane(shell)
}

@MainActor
private func assertTitleAndDateStayInFirstPane(_ shell: HostedShell) throws {
    let first = try #require(uiViewFrame(identifier: "spread-first", in: shell.window))
    let title = try #require(uiViewFrame(identifier: "today-title", in: shell.window))
    let date = try #require(uiViewFrame(identifier: "today-date", in: shell.window))
    let limit = first.maxX - 16 + 1
    let titleInside = title.maxX <= limit && title.minX >= first.minX - 1
    let dateInside = date.maxX <= limit && date.minX >= first.minX - 1
    #expect(titleInside)
    #expect(dateInside)
    #expect(title.width > 0)
    #expect(date.width > 0)
}
