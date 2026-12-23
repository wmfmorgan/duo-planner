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
        let poses: [(String, UIInterfaceOrientationMask)] = [("landscape", .landscape), ("portrait", .portrait)]
        for (name, mask) in poses {
            shell.window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            shell.scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { error in
                logLines.append("[safe-area] requestGeometryUpdate(\(name)) error: \(error)")
            }
            let rotated = await waitUntil(timeout: .seconds(8)) {
                let size = shell.window.bounds.size
                return name == "landscape" ? size.width > size.height : size.height > size.width
            }
            try await Task.sleep(for: .milliseconds(500))
            shell.window.layoutIfNeeded()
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
        let shell = try HostedShell(
            size: CGSize(width: 951, height: 669),
            horizontalSizeClass: .regular
        )
        defer { shell.close() }
        #expect(await shell.waitForSelectedTab(.today))
        #expect(await shell.waitForSpread())

        let first = try #require(shell.frame(identifier: "spread-first"))
        let gutter = try #require(shell.frame(identifier: "spread-gutter"))
        let second = try #require(shell.frame(identifier: "spread-second"))
        let content = try #require(shell.tabContentSafeRect())
        #expect(abs((first.width + gutter.width + second.width) - content.width) <= 1)
        if let bar = shell.tabBarFrame(), bar.height > bar.width {
            #expect(!first.intersects(bar))
            #expect(!gutter.intersects(bar))
            #expect(!second.intersects(bar))
        }
        savePNG(try shell.windowSnapshot(), named: "duo-spread-flat.png")
    }

    @Test func hostedSimulatedFoldsWriteSpreadPicturesAndKeepPanePositions() async throws {
        let vertical = try HostedShell(
            size: CGSize(width: 951, height: 669),
            horizontalSizeClass: .regular,
            postureOverride: .verticalDivision
        )
        defer { vertical.close() }
        #expect(await vertical.waitForSelectedTab(.today))
        #expect(await vertical.waitForSpread())
        let vFirst = try #require(vertical.frame(identifier: "spread-first"))
        let vGutter = try #require(vertical.frame(identifier: "spread-gutter"))
        let vSecond = try #require(vertical.frame(identifier: "spread-second"))
        #expect(vFirst.maxX <= vGutter.minX + 1)
        #expect(vGutter.maxX <= vSecond.minX + 1)
        #expect(vFirst.width != vSecond.width)
        savePNG(try vertical.windowSnapshot(), named: "duo-spread-vertical-fold.png")

        let horizontal = try HostedShell(
            size: CGSize(width: 669, height: 951),
            horizontalSizeClass: .regular,
            postureOverride: .horizontalDivision
        )
        defer { horizontal.close() }
        #expect(await horizontal.waitForSelectedTab(.today))
        #expect(await horizontal.waitForSpread())
        let hFirst = try #require(horizontal.frame(identifier: "spread-first"))
        let hGutter = try #require(horizontal.frame(identifier: "spread-gutter"))
        let hSecond = try #require(horizontal.frame(identifier: "spread-second"))
        #expect(hFirst.maxY <= hGutter.minY + 1)
        #expect(hGutter.maxY <= hSecond.minY + 1)
        #expect(hFirst.height != hSecond.height)
        savePNG(try horizontal.windowSnapshot(), named: "duo-spread-horizontal-fold.png")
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
        let first = try #require(host.frame(identifier: "spread-first"))
        let gutter = try #require(host.frame(identifier: "spread-gutter"))
        let second = try #require(host.frame(identifier: "spread-second"))
        #expect(first.minX > second.maxX - 1)
        #expect(gutter.minX >= second.maxX - 1)
        #expect(gutter.maxX <= first.minX + 1)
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
        let firstToken = try #require(tracker.firstToken)
        let secondToken = try #require(tracker.secondToken)

        let flatFirst = try #require(host.frame(identifier: "spread-first"))
        host.posture = .unfolded(
            DisplayPosture.spreadLayout(
                contentBounds: CGRect(x: 0, y: 0, width: 951, height: 669),
                division: CGRect(x: 360, y: 0, width: 20, height: 669)
            )
        )
        #expect(await waitUntil(timeout: .seconds(5)) {
            host.frame(identifier: "spread-first")?.width != flatFirst.width
        })
        #expect(tracker.firstAppearCount == 1)
        #expect(tracker.secondAppearCount == 1)
        #expect(tracker.firstToken == firstToken)
        #expect(tracker.secondToken == secondToken)

        host.posture = .unfolded(
            DisplayPosture.spreadLayout(
                contentBounds: CGRect(x: 0, y: 0, width: 669, height: 951),
                division: CGRect(x: 0, y: 360, width: 669, height: 20)
            )
        )
        host.resize(CGSize(width: 669, height: 951))
        #expect(await waitUntil(timeout: .seconds(5)) {
            (host.frame(identifier: "spread-gutter")?.width ?? 0) > 100
        })
        #expect(tracker.firstAppearCount == 1)
        #expect(tracker.secondAppearCount == 1)
        #expect(tracker.firstToken == firstToken)
        #expect(tracker.secondToken == secondToken)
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

    func waitForSpread() async -> Bool {
        await waitUntil(timeout: .seconds(5)) {
            self.frame(identifier: "spread-first") != nil
                && self.frame(identifier: "spread-gutter") != nil
                && self.frame(identifier: "spread-second") != nil
        }
    }

    func frame(identifier: String) -> CGRect? {
        accessibilityFrame(identifier: identifier, in: window)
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
    var firstAppearCount = 0
    var secondAppearCount = 0
    var firstToken: UUID?
    var secondToken: UUID?
}

private struct PaneProbe: View {
    var slot: String
    var tracker: PaneProbeTracker
    @State private var token = UUID()

    var body: some View {
        Text(slot)
            .accessibilityIdentifier(slot == "left" ? "spread-first" : "spread-second")
            .onAppear {
                if slot == "left" {
                    tracker.firstAppearCount += 1
                    tracker.firstToken = token
                } else {
                    tracker.secondAppearCount += 1
                    tracker.secondToken = token
                }
            }
    }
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

    var body: some View {
        TwoPageSpreadShell {
            PaneProbe(slot: "left", tracker: tracker)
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
        tracker: PaneProbeTracker = PaneProbeTracker()
    ) throws {
        self.tracker = tracker
        model = SpreadHostModel(posture: posture, layoutDirection: layoutDirection)
        let scene = try activeScene()
        window = UIWindow(windowScene: scene)
        host = UIHostingController(rootView: SpreadHostRoot(model: model, tracker: tracker))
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
            self.frame(identifier: "spread-first") != nil
                && self.frame(identifier: "spread-gutter") != nil
                && self.frame(identifier: "spread-second") != nil
        }
    }

    func waitUntilCount(_ count: Int) async -> Bool {
        await waitUntil(timeout: .seconds(5)) {
            self.tracker.firstAppearCount + self.tracker.secondAppearCount >= count
        }
    }

    func frame(identifier: String) -> CGRect? {
        accessibilityFrame(identifier: identifier, in: window)
    }
}

private func accessibilityFrame(identifier: String, in root: UIView) -> CGRect? {
    if root.accessibilityIdentifier == identifier {
        return root.convert(root.bounds, to: root.window)
    }
    for subview in root.subviews {
        if let frame = accessibilityFrame(identifier: identifier, in: subview) {
            return frame
        }
    }
    if let elements = root.accessibilityElements {
        for element in elements {
            if let view = element as? UIView, view.accessibilityIdentifier == identifier {
                return view.convert(view.bounds, to: root.window)
            }
            if let object = element as? NSObject, object.accessibilityIdentifier == identifier {
                return object.accessibilityFrame
            }
        }
    }
    return nil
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
