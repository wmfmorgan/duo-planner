import SwiftData
import SwiftUI
import Testing
import UIKit
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
@Suite(.serialized)
struct TabShellTests {
    @Test func tabSelectionFollowsRouterToTabBar() async throws {
        let shell = try HostedShell()
        defer { shell.close() }
        #expect(await shell.waitForSelectedTab(.today))

        shell.router.selectedTab = .vision
        #expect(shell.router.selectedTab == .vision)
        #expect(await shell.waitForSelectedTab(.vision))
    }

    @Test func openGoalShowsGoalsTab() async throws {
        let shell = try HostedShell()
        defer { shell.close() }
        #expect(await shell.waitForSelectedTab(.today))

        shell.router.openGoal(id: UUID())
        #expect(shell.router.selectedTab == .goals)
        #expect(await shell.waitForSelectedTab(.goals))
    }

    @Test func showOnSpreadShowsTodayTab() async throws {
        let shell = try HostedShell()
        defer { shell.close() }
        shell.router.selectedTab = .tasks
        #expect(await shell.waitForSelectedTab(.tasks))

        let week = try #require(PeriodKey(rawValue: "2026-W16"))
        shell.router.showOnSpread(goalID: UUID(), periodKey: week)
        #expect(shell.router.activeSpread == week)
        #expect(await shell.waitForSelectedTab(.today))
    }

    @Test func appLaunchOpensTodayOnLocalDayPeriod() throws {
        let before = PeriodKey.day(containing: Date(), timeZone: .current)
        let router = DuoPlannerApp.makeRouter()
        let after = PeriodKey.day(containing: Date(), timeZone: .current)
        #expect(router.selectedTab == .today)
        #expect(router.activeSpread.level == .day)
        #expect([before, after].contains(router.activeSpread))

        let instant = try #require(ISO8601DateFormatter().date(from: "2026-04-15T02:00:00Z"))
        let losAngeles = try #require(TimeZone(identifier: "America/Los_Angeles"))
        #expect(DuoPlannerApp.makeRouter(now: instant, timeZone: losAngeles).activeSpread.rawValue == "2026-04-14")
    }

    @Test(arguments: [PlannerTab.goals, .tasks, .vision])
    func placeholderCopyDoesNotTruncateAtAccessibility3On390ptWidth(tab: PlannerTab) async throws {
        let large = try await hostedPlaceholder(tab: tab, typeSize: .large)
        defer { large.window.isHidden = true }
        let accessibility = try await hostedPlaceholder(tab: tab, typeSize: .accessibility3)
        defer { accessibility.window.isHidden = true }

        #expect(accessibility.scroll.contentSize.width <= accessibility.scroll.bounds.width + 0.5)
        #expect(accessibility.scroll.contentSize.height > large.scroll.contentSize.height)
    }

    @Test func todayDrawsContentAfterLaunch() async throws {
        let shell = try HostedShell()
        defer { shell.close() }
        #expect(await shell.waitForSelectedTab(.today))

        let tabBarController = try #require(shell.tabBarController)
        let contentView = try #require(tabBarController.selectedViewController?.view)
        let sampleRect = try sampleContentRect(contentView: contentView, shell: shell)

        var foundContrast = false
        let deadline = ContinuousClock.now + .seconds(5)
        while ContinuousClock.now <= deadline {
            let image = try shell.windowSnapshot()
            savePNG(image, named: "duo-today-portrait.png")
            let contrasting = try contrastingPixelCount(in: image, sampleRectInWindow: sampleRect)
            if contrasting >= 100 {
                foundContrast = true
                break
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(foundContrast, "Today content area lacked text-level contrast pixels (need >= 100 at 1x)")
    }

    @Test func verticalTabBarIsIncludedInShellSafeAreaInsets() async throws {
        var logLines: [String] = []
        defer { SafeAreaLog.write(lines: logLines) }
        let shell = try HostedShell()
        defer { shell.close() }
        shell.router.selectedTab = .goals
        #expect(await shell.waitForSelectedTab(.goals))

        var sideBarObserved = false
        let poses: [(String, UIInterfaceOrientationMask, Bool)] = [
            ("landscape", .landscape, true),
            ("portrait", .portrait, false),
        ]
        for (name, mask, landscape) in poses {
            let rotated = try await rotateScene(shell, to: mask, landscape: landscape) { error in
                logLines.append("[safe-area] requestGeometryUpdate(\(name)) error: \(error)")
            }
            if !rotated {
                logLines.append("[safe-area] window did not reach \(name); size=\(shell.window.bounds.size)")
            }
            #expect(rotated, "window did not reach \(name)")

            let tabBarController = try #require(shell.tabBarController, "UITabBarController not found")
            let contentView = try #require(tabBarController.selectedViewController?.view)
            let insets = contentView.safeAreaInsets
            let safeRect = contentView.convert(contentView.bounds.inset(by: insets), to: shell.window)
            let bar = try #require(shell.tabBarFrame(), "tab bar frame missing in \(name)")
            let vertical = bar.height > bar.width
            let edge = vertical ? (bar.midX < shell.window.bounds.midX ? "left" : "right") : "bottom"
            logLines.append(
                "[safe-area] pose=\(name) orientation=\(orientationName(shell.scene.effectiveGeometry.interfaceOrientation)) window=\(shell.window.bounds.size) barEdge=\(edge) barFrame=\(bar) insets(top=\(insets.top) left=\(insets.left) bottom=\(insets.bottom) right=\(insets.right)) windowInsets=\(shell.window.safeAreaInsets)"
            )
            let snapshot = try shell.windowSnapshot()
            savePNG(snapshot, named: name == "portrait" ? "duo-shell-portrait.png" : "duo-shell-landscape.png")

            if vertical {
                sideBarObserved = true
                #expect(edge == "left" ? insets.left > insets.right : insets.right > insets.left)
                let strips = verticalTabBarPixelStrips(
                    safeRect: safeRect,
                    windowBounds: shell.window.bounds,
                    barOnLeft: edge == "left"
                )
                let insetCount = try contrastingPixelCount(
                    in: snapshot,
                    sampleRectInWindow: strips.inset,
                    channelThreshold: tabBarPixelChannelThreshold,
                    sampleStep: 1
                )
                let contentCount = try contrastingPixelCount(
                    in: snapshot,
                    sampleRectInWindow: strips.content,
                    channelThreshold: tabBarPixelChannelThreshold,
                    sampleStep: 1
                )
                logLines.append(
                    "[tab-bar-pixels] pose=\(name) inset=\(strips.inset) count=\(insetCount) content=\(strips.content) count=\(contentCount)"
                )
                #expect(
                    insetCount >= 100,
                    "\(name): vertical tab bar inset strip has \(insetCount) contrasting pixels (need >= 100)"
                )
                #expect(
                    contentCount == 0,
                    "\(name): vertical tab bar content probe has \(contentCount) contrasting pixels (need 0)"
                )
            } else {
                #expect(
                    !safeRect.insetBy(dx: 0.5, dy: 0.5).intersects(bar),
                    "\(name): tab bar overlaps the shell safe area"
                )
            }
        }
        #expect(sideBarObserved)
    }

    @Test func hostedRegularSpreadFillsContentWidthAndAvoidsVerticalTabBar() async throws {
        let shell = try HostedShell(size: nil, horizontalSizeClass: .regular)
        defer { shell.close() }
        #expect(await shell.waitForSelectedTab(.today))
        #expect(try await rotateScene(shell, to: .landscape, landscape: true))

        let snapshot = try shell.windowSnapshot()
        savePNG(snapshot, named: "duo-spread-flat.png")
        try assertSpreadSafeContentWidth(shell: shell)
        let safeRect = try #require(shell.tabContentSafeRect(), "tab content safe rect missing")
        let flatMatch = try findGutterBand(in: snapshot, safeRect: safeRect, axis: .sideBySide)
        let band = try #require(flatMatch, "gutter band not found in flat spread picture")
        #expect(abs(band.width - 24) <= 1)
        #expect(abs(band.center - safeRect.midX) <= 1)
        try assertGutterBandAvoidsVerticalTabBarInset(band: band, safeRect: safeRect, shell: shell)
    }

    @Test func hostedSimulatedFoldsWriteSpreadPicturesAndKeepPanePositions() async throws {
        let vertical = try HostedShell(
            size: nil,
            horizontalSizeClass: .regular,
            postureOverride: .verticalDivision
        )
        defer { vertical.close() }
        #expect(await vertical.waitForSelectedTab(.today))
        #expect(try await rotateScene(vertical, to: .landscape, landscape: true))

        let verticalSnapshot = try vertical.windowSnapshot()
        savePNG(verticalSnapshot, named: "duo-spread-vertical-fold.png")
        try assertSpreadSafeContentWidth(shell: vertical)
        let vSafe = try #require(vertical.tabContentSafeRect(), "tab content safe rect missing")
        let verticalMatch = try findGutterBand(in: verticalSnapshot, safeRect: vSafe, axis: .sideBySide)
        let vBand = try #require(verticalMatch, "gutter band not found in vertical-fold picture")
        #expect(vBand.width >= 23)
        #expect(abs(vBand.center - (vSafe.minX + vSafe.width * 0.4)) <= 1)
        let vLeft = vBand.start - vSafe.minX
        let vRight = vSafe.maxX - vBand.end
        #expect(abs(vLeft - vRight) > 1)

        let horizontal = try HostedShell(
            size: nil,
            horizontalSizeClass: .regular,
            postureOverride: .horizontalDivision
        )
        defer { horizontal.close() }
        #expect(await horizontal.waitForSelectedTab(.today))
        #expect(try await rotateScene(horizontal, to: .portrait, landscape: false))

        let horizontalSnapshot = try horizontal.windowSnapshot()
        savePNG(horizontalSnapshot, named: "duo-spread-horizontal-fold.png")
        try assertSpreadSafeContentWidth(shell: horizontal)
        let hSafe = try #require(horizontal.tabContentSafeRect(), "tab content safe rect missing")
        let horizontalMatch = try findGutterBand(in: horizontalSnapshot, safeRect: hSafe, axis: .stacked)
        let hBand = try #require(horizontalMatch, "gutter band not found in horizontal-fold picture")
        #expect(hBand.width >= 23)
        #expect(abs(hBand.center - (hSafe.minY + hSafe.height * 0.4)) <= 1)
        let hTop = hBand.start - hSafe.minY
        let hBottom = hSafe.maxY - hBand.end
        #expect(abs(hTop - hBottom) > 1)
    }

    @Test func hostedRightToLeftPutsLeftPaneOnTheRightWithGutterBetween() async throws {
        let host = try HostedSpread(
            size: CGSize(width: 951, height: 669),
            layoutDirection: .rightToLeft,
            posture: .unfolded(
                DisplayPosture.spreadLayout(
                    contentBounds: CGRect(x: 0, y: 0, width: 951, height: 669),
                    division: nil
                )
            )
        )
        defer { host.close() }
        #expect(await host.waitForSpread())
        let first = try #require(host.paneFrame(identifier: "spread-first"))
        let second = try #require(host.paneFrame(identifier: "spread-second"))
        #expect(first.minX > second.maxX - 1)
        #expect(abs(gutterLength(first: first, second: second, axis: .sideBySide) - 24) <= 1)
    }

    @Test func emptyLeftPaneStillPlacesRightPaneAtSecondRect() async throws {
        let layout = DisplayPosture.spreadLayout(
            contentBounds: CGRect(x: 0, y: 0, width: 951, height: 669),
            division: nil
        )
        let host = try HostedSpread(
            size: CGSize(width: 951, height: 669),
            layoutDirection: .leftToRight,
            posture: .unfolded(layout),
            emptyLeft: true
        )
        defer { host.close() }
        #expect(await host.waitForSpread())
        let second = try #require(host.paneFrame(identifier: "spread-second"))
        #expect(abs(second.minX - layout.second.minX) <= 1)
        #expect(abs(second.width - layout.second.width) <= 1)
    }

    @Test func paneProbeIdentitySurvivesFlatVerticalAndHorizontalLayouts() async throws {
        let tracker = PaneProbeTracker()
        let host = try HostedSpread(
            size: CGSize(width: 951, height: 669),
            layoutDirection: .leftToRight,
            posture: .unfolded(
                DisplayPosture.spreadLayout(
                    contentBounds: CGRect(x: 0, y: 0, width: 951, height: 669),
                    division: nil
                )
            ),
            tracker: tracker
        )
        defer { host.close() }
        #expect(await host.waitUntilCount(2))
        #expect(tracker.firstMakeCount == 1)
        #expect(tracker.secondMakeCount == 1)
        let firstView = try #require(tracker.firstView)
        let secondView = try #require(tracker.secondView)

        let flatFirst = try #require(host.paneFrame(identifier: "spread-first"))
        let vertical = DisplayPosture.spreadLayout(
            contentBounds: CGRect(x: 0, y: 0, width: 951, height: 669),
            division: CGRect(x: 360, y: 0, width: 20, height: 669)
        )
        host.posture = .unfolded(vertical)
        #expect(await waitUntil(timeout: .seconds(5)) {
            host.paneFrame(identifier: "spread-first")?.width != flatFirst.width
        })
        let vFirst = try #require(host.paneFrame(identifier: "spread-first"))
        let vSecond = try #require(host.paneFrame(identifier: "spread-second"))
        #expect(abs(gutterLength(first: vFirst, second: vSecond, axis: .sideBySide) - vertical.gutter.width) <= 1)
        #expect(tracker.firstMakeCount == 1)
        #expect(tracker.secondMakeCount == 1)
        #expect(tracker.firstView === firstView)
        #expect(tracker.secondView === secondView)

        let horizontal = DisplayPosture.spreadLayout(
            contentBounds: CGRect(x: 0, y: 0, width: 669, height: 951),
            division: CGRect(x: 0, y: 360, width: 669, height: 20)
        )
        host.posture = .unfolded(horizontal)
        host.resize(CGSize(width: 669, height: 951))
        #expect(await waitUntil(timeout: .seconds(5)) {
            host.paneFrame(identifier: "spread-first")?.height != vFirst.height
        })
        let hFirst = try #require(host.paneFrame(identifier: "spread-first"))
        let hSecond = try #require(host.paneFrame(identifier: "spread-second"))
        #expect(abs(gutterLength(first: hFirst, second: hSecond, axis: .stacked) - horizontal.gutter.height) <= 1)
        #expect(tracker.firstMakeCount == 1)
        #expect(tracker.secondMakeCount == 1)
        #expect(tracker.firstView === firstView)
        #expect(tracker.secondView === secondView)
    }
}

@MainActor
private final class HostedShell {
    let router: PlannerRouter
    let scene: UIWindowScene
    let window: UIWindow
    private let container: ModelContainer

    init(
        size: CGSize? = nil,
        horizontalSizeClass: UIUserInterfaceSizeClass? = nil,
        postureOverride: DisplayPostureOverride = .automatic
    ) throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        router = PlannerRouter(activeSpread: day)
        let schema = Schema(versionedSchema: DuoPlannerSchemaV2.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        container = try ModelContainer(for: schema, migrationPlan: DuoPlannerMigrationPlan.self, configurations: config)
        scene = try activeScene()
        window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(
            rootView: RootShellView(router: router, postureOverride: postureOverride).modelContainer(container)
        )
        window.frame = size.map { CGRect(origin: .zero, size: $0) } ?? scene.coordinateSpace.bounds
        if let horizontalSizeClass {
            window.traitOverrides.horizontalSizeClass = horizontalSizeClass
            window.rootViewController?.traitOverrides.horizontalSizeClass = horizontalSizeClass
        }
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
    }

    func close() {
        window.isHidden = true
        window.rootViewController = nil
    }

    var tabBarController: UITabBarController? {
        guard let root = window.rootViewController else { return nil }
        var pending = [root]
        var index = 0
        while index < pending.count {
            let next = pending[index]
            index += 1
            if let found = next as? UITabBarController { return found }
            pending += next.children
        }
        return nil
    }

    func waitForSelectedTab(_ tab: PlannerTab) async -> Bool {
        let expected = PlannerTab.allCases.firstIndex(of: tab)
        return await waitUntil {
            guard let expected, let controller = self.tabBarController else { return false }
            return self.router.selectedTab == tab && controller.selectedIndex == expected
        }
    }

    func tabBarFrame() -> CGRect? {
        guard let bar = tabBarController?.tabBar, !bar.isHidden, bar.window != nil, !bar.frame.isEmpty else {
            return nil
        }
        return bar.convert(bar.bounds, to: window)
    }

    func tabContentSafeRect() -> CGRect? {
        guard let contentView = tabBarController?.selectedViewController?.view else { return nil }
        let insets = contentView.safeAreaInsets
        return contentView.convert(contentView.bounds.inset(by: insets), to: window)
    }

    func windowSnapshot() throws -> UIImage {
        let renderer = UIGraphicsImageRenderer(bounds: window.bounds)
        return renderer.image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
    }
}

@MainActor
private final class PaneProbeTracker {
    var firstMakeCount = 0
    var secondMakeCount = 0
    var firstView: UIView?
    var secondView: UIView?

    func recordMake(slot: String, view: UIView) {
        if slot == "left" {
            firstMakeCount += 1
            firstView = view
        } else {
            secondMakeCount += 1
            secondView = view
        }
    }
}

private struct PaneProbe: UIViewRepresentable {
    var slot: String
    var tracker: PaneProbeTracker

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.accessibilityIdentifier = slot == "left" ? "spread-first" : "spread-second"
        view.backgroundColor = .clear
        tracker.recordMake(slot: slot, view: view)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}
}

@MainActor
@Observable
private final class SpreadHostModel {
    var posture: DisplayPosture
    var layoutDirection: LayoutDirection

    init(posture: DisplayPosture, layoutDirection: LayoutDirection) {
        self.posture = posture
        self.layoutDirection = layoutDirection
    }
}

private struct SpreadHostRoot: View {
    @Bindable var model: SpreadHostModel
    var tracker: PaneProbeTracker
    var emptyLeft: Bool

    var body: some View {
        TwoPageSpreadShell {
            if emptyLeft {
                EmptyView()
            } else {
                PaneProbe(slot: "left", tracker: tracker)
            }
        } right: {
            PaneProbe(slot: "right", tracker: tracker)
        }
        .environment(\.displayPosture, model.posture)
        .environment(\.layoutDirection, model.layoutDirection)
    }
}

@MainActor
private final class HostedSpread {
    let window: UIWindow
    private let host: UIHostingController<SpreadHostRoot>
    private let tracker: PaneProbeTracker
    private let model: SpreadHostModel
    var posture: DisplayPosture {
        get { model.posture }
        set { model.posture = newValue }
    }

    init(
        size: CGSize,
        layoutDirection: LayoutDirection,
        posture: DisplayPosture,
        tracker: PaneProbeTracker = PaneProbeTracker(),
        emptyLeft: Bool = false
    ) throws {
        self.tracker = tracker
        model = SpreadHostModel(posture: posture, layoutDirection: layoutDirection)
        let scene = try activeScene()
        window = UIWindow(windowScene: scene)
        host = UIHostingController(
            rootView: SpreadHostRoot(model: model, tracker: tracker, emptyLeft: emptyLeft)
        )
        window.rootViewController = host
        window.frame = CGRect(origin: .zero, size: size)
        window.traitOverrides.horizontalSizeClass = .regular
        host.traitOverrides.horizontalSizeClass = .regular
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
    }

    func resize(_ size: CGSize) {
        window.frame = CGRect(origin: .zero, size: size)
        window.layoutIfNeeded()
        host.view.layoutIfNeeded()
    }

    func close() {
        window.isHidden = true
        window.rootViewController = nil
    }

    func waitForSpread() async -> Bool {
        await waitUntil(timeout: .seconds(5)) {
            if self.host.rootView.emptyLeft {
                return self.paneFrame(identifier: "spread-second") != nil
            }
            return self.paneFrame(identifier: "spread-first") != nil
                && self.paneFrame(identifier: "spread-second") != nil
        }
    }

    func waitUntilCount(_ count: Int) async -> Bool {
        await waitUntil(timeout: .seconds(5)) {
            self.tracker.firstMakeCount + self.tracker.secondMakeCount >= count
        }
    }

    func paneFrame(identifier: String) -> CGRect? {
        uiViewFrame(identifier: identifier, in: window)
    }
}

@MainActor
private func uiViewFrame(identifier: String, in root: UIView) -> CGRect? {
    if root.accessibilityIdentifier == identifier {
        return root.convert(root.bounds, to: root.window)
    }
    for subview in root.subviews {
        if let frame = uiViewFrame(identifier: identifier, in: subview) {
            return frame
        }
    }
    return nil
}

private struct GutterBand {
    var start: CGFloat
    var end: CGFloat
    var width: CGFloat { end - start }
    var center: CGFloat { (start + end) / 2 }
}

private let gutterFillRGB: (UInt8, UInt8, UInt8) = (239, 236, 229)
private let gutterCreaseRGB: (UInt8, UInt8, UInt8) = (221, 215, 204)
private let gutterPixelTolerance: UInt8 = 3

@MainActor
private func rotateScene(
    _ shell: HostedShell,
    to mask: UIInterfaceOrientationMask,
    landscape: Bool,
    onGeometryError: ((Error) -> Void)? = nil
) async throws -> Bool {
    shell.window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
    shell.scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { error in
        onGeometryError?(error)
    }
    let rotated = await waitUntil(timeout: .seconds(8)) {
        let size = shell.window.bounds.size
        return landscape ? size.width > size.height : size.height > size.width
    }
    try await Task.sleep(for: .milliseconds(500))
    shell.window.layoutIfNeeded()
    return rotated
}

@MainActor
private func assertSpreadSafeContentWidth(shell: HostedShell) throws {
    let safeRect = try #require(shell.tabContentSafeRect(), "tab content safe rect missing")
    let windowInsets = shell.window.safeAreaInsets
    let expectedWidth = shell.window.bounds.width - windowInsets.left - windowInsets.right
    #expect(
        abs(safeRect.width - expectedWidth) <= 1,
        "safe content width \(safeRect.width) != window minus window horizontal insets (\(expectedWidth))"
    )
}

@MainActor
private func assertGutterBandAvoidsVerticalTabBarInset(
    band: GutterBand,
    safeRect: CGRect,
    shell: HostedShell
) throws {
    guard let bar = shell.tabBarFrame(), bar.height > bar.width else { return }
    let edge = bar.midX < shell.window.bounds.midX ? "left" : "right"
    let strips = verticalTabBarPixelStrips(
        safeRect: safeRect,
        windowBounds: shell.window.bounds,
        barOnLeft: edge == "left"
    )
    let gutterRect = CGRect(
        x: band.start,
        y: safeRect.minY,
        width: band.width,
        height: safeRect.height
    )
    #expect(
        !gutterRect.intersects(strips.inset),
        "gutter band overlaps vertical tab bar inset strip"
    )
}

@MainActor
private func findGutterBand(
    in image: UIImage,
    safeRect: CGRect,
    axis: SplitAxis
) throws -> GutterBand? {
    let cgImage = try #require(image.cgImage, "findGutterBand: UIImage has no cgImage")
    let scale = image.scale
    let imgW = cgImage.width
    let imgH = cgImage.height
    try #require(imgW > 0 && imgH > 0, "findGutterBand: image has zero size")

    let colorSpace = try #require(CGColorSpace(name: CGColorSpace.sRGB), "findGutterBand: sRGB unavailable")
    let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
    let context = try #require(
        CGContext(
            data: nil,
            width: imgW,
            height: imgH,
            bitsPerComponent: 8,
            bytesPerRow: imgW * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ),
        "findGutterBand: could not create CGContext"
    )
    context.draw(cgImage, in: CGRect(x: 0, y: 0, width: imgW, height: imgH))
    let normalized = try #require(context.data, "findGutterBand: bitmap has no data")
    let ptr = normalized.assumingMemoryBound(to: UInt8.self)
    let bytesPerRow = context.bytesPerRow

    func rgb(at x: Int, y: Int) -> (UInt8, UInt8, UInt8)? {
        guard x >= 0, y >= 0, x < imgW, y < imgH else { return nil }
        let offset = y * bytesPerRow + x * 4
        return (ptr[offset], ptr[offset + 1], ptr[offset + 2])
    }

    func matchesTarget(_ rgb: (UInt8, UInt8, UInt8), _ target: (UInt8, UInt8, UInt8)) -> Bool {
        abs(Int(rgb.0) - Int(target.0)) <= Int(gutterPixelTolerance)
            && abs(Int(rgb.1) - Int(target.1)) <= Int(gutterPixelTolerance)
            && abs(Int(rgb.2) - Int(target.2)) <= Int(gutterPixelTolerance)
    }

    func pixelMatchesBand(x: Int, y: Int) -> Bool {
        guard let rgb = rgb(at: x, y: y) else { return false }
        return matchesTarget(rgb, gutterFillRGB) || matchesTarget(rgb, gutterCreaseRGB)
    }

    func pixelMatchesCrease(x: Int, y: Int) -> Bool {
        guard let rgb = rgb(at: x, y: y) else { return false }
        return matchesTarget(rgb, gutterCreaseRGB)
    }

    let scanStart: Int
    let scanEnd: Int
    let bandMatches: (Int) -> Bool
    let creaseAt: (Int) -> Bool

    switch axis {
    case .sideBySide:
        let yPx = min(imgH - 1, max(0, Int((safeRect.midY * scale).rounded())))
        scanStart = min(imgW, max(0, Int(ceil(safeRect.minX * scale))))
        scanEnd = min(imgW, max(scanStart, Int(floor(safeRect.maxX * scale))))
        bandMatches = { pixelMatchesBand(x: $0, y: yPx) }
        creaseAt = { pixelMatchesCrease(x: $0, y: yPx) }
    case .stacked:
        let xPx = min(imgW - 1, max(0, Int((safeRect.midX * scale).rounded())))
        scanStart = min(imgH, max(0, Int(ceil(safeRect.minY * scale))))
        scanEnd = min(imgH, max(scanStart, Int(floor(safeRect.maxY * scale))))
        bandMatches = { pixelMatchesBand(x: xPx, y: $0) }
        creaseAt = { pixelMatchesCrease(x: xPx, y: $0) }
    }

    var runs: [(start: Int, end: Int, hasCrease: Bool)] = []
    var inRun = false
    var runStart = scanStart
    var runHasCrease = false
    for position in scanStart..<scanEnd {
        if bandMatches(position) {
            if !inRun {
                runStart = position
                inRun = true
                runHasCrease = false
            }
            if creaseAt(position) { runHasCrease = true }
        } else if inRun {
            runs.append((runStart, position, runHasCrease))
            inRun = false
        }
    }
    if inRun {
        runs.append((runStart, scanEnd, runHasCrease))
    }

    let minimumPx = Int(ceil(22 * scale))
    guard let best = runs
        .filter({ $0.hasCrease && ($0.end - $0.start) >= minimumPx })
        .max(by: { ($0.end - $0.start) < ($1.end - $1.start) })
    else { return nil }

    return GutterBand(start: CGFloat(best.start) / scale, end: CGFloat(best.end) / scale)
}

private func gutterLength(first: CGRect, second: CGRect, axis: SplitAxis) -> CGFloat {
    switch axis {
    case .sideBySide:
        return max(second.minX, first.minX) - min(first.maxX, second.maxX)
    case .stacked:
        return max(second.minY, first.minY) - min(first.maxY, second.maxY)
    }
}

@MainActor
private func hostedPlaceholder(tab: PlannerTab, typeSize: DynamicTypeSize) async throws -> (window: UIWindow, scroll: UIScrollView) {
    let scene = try activeScene()
    let window = UIWindow(windowScene: scene)
    let host = UIHostingController(
        rootView: TabPlaceholderView(tab: tab)
            .environment(\.dynamicTypeSize, typeSize)
            .environment(\.displayPosture, .folded)
    )
    window.rootViewController = host
    window.frame = CGRect(x: 0, y: 0, width: 390, height: scene.coordinateSpace.bounds.height)
    window.makeKeyAndVisible()
    host.view.layoutIfNeeded()
    let found = await waitUntil { findScrollView(in: host.view) != nil }
    let scroll = try #require(found ? findScrollView(in: host.view) : nil, "UIScrollView not found")
    return (window, scroll)
}

@MainActor
private func findScrollView(in root: UIView) -> UIScrollView? {
    var match: UIScrollView?
    var pending = [root]
    while let view = pending.popLast() {
        if match == nil, let scroll = view as? UIScrollView { match = scroll }
        pending += view.subviews
    }
    return match
}

@MainActor
private func activeScene() throws -> UIWindowScene {
    try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
}

@MainActor
private func waitUntil(timeout: Duration = .seconds(5), _ condition: () -> Bool) async -> Bool {
    let deadline = ContinuousClock.now + timeout
    while !condition() {
        if ContinuousClock.now > deadline { return false }
        try? await Task.sleep(for: .milliseconds(50))
    }
    return true
}

@MainActor
private func sampleContentRect(contentView: UIView, shell: HostedShell) throws -> CGRect {
    let insets = contentView.safeAreaInsets
    let safeInContent = contentView.bounds.inset(by: insets)
    let safeRect = contentView.convert(safeInContent, to: shell.window)
    #expect(!safeRect.isEmpty, "sample rect empty")
    return safeRect
}

private let tabBarPixelChannelThreshold: UInt8 = 24
private let tabBarContentProbeWidth: CGFloat = 16

private func verticalTabBarPixelStrips(
    safeRect: CGRect,
    windowBounds: CGRect,
    barOnLeft: Bool
) -> (inset: CGRect, content: CGRect) {
    if barOnLeft {
        let inset = CGRect(
            x: windowBounds.minX,
            y: windowBounds.minY,
            width: safeRect.minX - windowBounds.minX,
            height: windowBounds.height
        )
        let content = CGRect(
            x: safeRect.minX,
            y: safeRect.minY,
            width: tabBarContentProbeWidth,
            height: safeRect.height
        )
        return (inset, content)
    }
    let inset = CGRect(
        x: safeRect.maxX,
        y: windowBounds.minY,
        width: windowBounds.maxX - safeRect.maxX,
        height: windowBounds.height
    )
    let content = CGRect(
        x: safeRect.maxX - tabBarContentProbeWidth,
        y: safeRect.minY,
        width: tabBarContentProbeWidth,
        height: safeRect.height
    )
    return (inset, content)
}

@MainActor
private func savePNG(_ image: UIImage, named filename: String) {
    let url = SafeAreaLog.directory.appendingPathComponent(filename)
    guard let data = image.pngData() else { return }
    try? data.write(to: url)
}

private func contrastingPixelCount(
    in image: UIImage,
    sampleRectInWindow: CGRect,
    channelThreshold: UInt8 = 60,
    sampleStep: Int? = nil
) throws -> Int {
    let cgImage = try #require(image.cgImage, "contrastingPixelCount: UIImage has no cgImage")
    let scale = image.scale
    let imgW = cgImage.width
    let imgH = cgImage.height
    try #require(imgW > 0 && imgH > 0, "contrastingPixelCount: image has zero size")

    let colorSpace = try #require(CGColorSpace(name: CGColorSpace.sRGB), "contrastingPixelCount: sRGB color space unavailable")
    let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
    let context = try #require(
        CGContext(
            data: nil,
            width: imgW,
            height: imgH,
            bitsPerComponent: 8,
            bytesPerRow: imgW * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ),
        "contrastingPixelCount: could not create 8-bit sRGB CGContext"
    )
    defer { withExtendedLifetime(context) {} }
    context.draw(cgImage, in: CGRect(x: 0, y: 0, width: imgW, height: imgH))
    let normalized = try #require(context.data, "contrastingPixelCount: normalized bitmap has no data")
    let ptr = normalized.assumingMemoryBound(to: UInt8.self)
    let bytesPerRow = context.bytesPerRow
    let bytesPerPixel = 4

    let x0 = max(0, Int(floor(sampleRectInWindow.minX * scale)))
    let y0 = max(0, Int(floor(sampleRectInWindow.minY * scale)))
    let x1 = min(imgW, Int(ceil(sampleRectInWindow.maxX * scale)))
    let y1 = min(imgH, Int(ceil(sampleRectInWindow.maxY * scale)))
    try #require(x1 > x0 && y1 > y0, "contrastingPixelCount: sample rect empty after clamping to \(imgW)x\(imgH)")

    var histogram: [UInt32: Int] = [:]
    var samples: [(UInt8, UInt8, UInt8)] = []
    let step = max(1, sampleStep ?? Int(scale.rounded()))
    for y in stride(from: y0, to: y1, by: step) {
        for x in stride(from: x0, to: x1, by: step) {
            let offset = y * bytesPerRow + x * bytesPerPixel
            let r = ptr[offset]
            let g = ptr[offset + 1]
            let b = ptr[offset + 2]
            let key = UInt32(r) << 16 | UInt32(g) << 8 | UInt32(b)
            histogram[key, default: 0] += 1
            samples.append((r, g, b))
        }
    }
    let dominantKey = try #require(
        histogram.max(by: { $0.value < $1.value })?.key,
        "contrastingPixelCount: no pixels sampled"
    )
    let dr = UInt8((dominantKey >> 16) & 0xFF)
    let dg = UInt8((dominantKey >> 8) & 0xFF)
    let db = UInt8(dominantKey & 0xFF)

    var count = 0
    for (r, g, b) in samples {
        let diff = max(abs(Int(r) - Int(dr)), abs(Int(g) - Int(dg)), abs(Int(b) - Int(db)))
        if diff > Int(channelThreshold) { count += 1 }
    }
    return count
}

private enum SafeAreaLog {
    static var directory: URL { FileManager.default.temporaryDirectory }

    static var url: URL {
        directory.appendingPathComponent("duo-safe-area-measurements.txt")
    }

    static func write(lines: [String]) {
        guard !lines.isEmpty else { return }
        let payload = lines.joined(separator: "\n") + "\n"
        try? payload.write(to: url, atomically: true, encoding: .utf8)
    }
}

private func orientationName(_ orientation: UIInterfaceOrientation) -> String {
    switch orientation {
    case .portrait: "portrait"
    case .portraitUpsideDown: "portraitUpsideDown"
    case .landscapeLeft: "landscapeLeft"
    case .landscapeRight: "landscapeRight"
    default: "unknown"
    }
}
