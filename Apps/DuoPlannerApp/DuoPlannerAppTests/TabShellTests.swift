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
        SafeAreaLog.clear()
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
        SafeAreaLog.clear()
        let shell = try HostedShell()
        defer { shell.close() }
        shell.router.selectedTab = .goals
        #expect(await shell.waitForSelectedTab(.goals))

        var sideBarObserved = false
        let poses: [(String, UIInterfaceOrientationMask)] = [("landscape", .landscape), ("portrait", .portrait)]
        for (name, mask) in poses {
            shell.window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            shell.scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { error in
                SafeAreaLog.append("[safe-area] requestGeometryUpdate(\(name)) error: \(error)")
            }
            let rotated = await waitUntil(timeout: .seconds(8)) {
                let size = shell.window.bounds.size
                return name == "landscape" ? size.width > size.height : size.height > size.width
            }
            try await Task.sleep(for: .milliseconds(500))
            shell.window.layoutIfNeeded()
            if !rotated {
                SafeAreaLog.append("[safe-area] window did not reach \(name); size=\(shell.window.bounds.size)")
            }
            #expect(rotated, "window did not reach \(name)")

            let tabBarController = try #require(shell.tabBarController, "UITabBarController not found")
            let contentView = try #require(tabBarController.selectedViewController?.view)
            let insets = contentView.safeAreaInsets
            let safeRect = contentView.convert(contentView.bounds.inset(by: insets), to: shell.window)
            let bar = try #require(shell.tabBarFrame(), "tab bar frame missing in \(name)")
            let vertical = bar.height > bar.width
            let edge = vertical ? (bar.midX < shell.window.bounds.midX ? "left" : "right") : "bottom"
            SafeAreaLog.append(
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
                SafeAreaLog.append(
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
        if !sideBarObserved { SafeAreaLog.append("[safe-area] side bar not observed") }
    }
}

@MainActor
private final class HostedShell {
    let router: PlannerRouter
    let scene: UIWindowScene
    let window: UIWindow
    private let container: ModelContainer

    init() throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        router = PlannerRouter(activeSpread: day)
        let schema = Schema(versionedSchema: DuoPlannerSchemaV2.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        container = try ModelContainer(for: schema, migrationPlan: DuoPlannerMigrationPlan.self, configurations: config)
        scene = try activeScene()
        window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: RootShellView(router: router).modelContainer(container))
        window.frame = scene.coordinateSpace.bounds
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

    func windowSnapshot() throws -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = window.screen?.scale ?? window.windowScene?.screen.scale ?? 1
        format.preferredRange = .standard
        let renderer = UIGraphicsImageRenderer(bounds: window.bounds, format: format)
        return renderer.image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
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
    var safeRect = contentView.convert(safeInContent, to: shell.window)
    if let bar = shell.tabBarFrame() {
        safeRect = safeRect.subtracting(bar)
    }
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
    try #require(cgImage.bitsPerComponent == 8, "contrastingPixelCount: expected 8 bitsPerComponent, got \(cgImage.bitsPerComponent)")
    try #require(cgImage.bitsPerPixel == 32, "contrastingPixelCount: expected 32 bitsPerPixel, got \(cgImage.bitsPerPixel)")

    let scale = image.scale
    let imgW = cgImage.width
    let imgH = cgImage.height
    try #require(imgW > 0 && imgH > 0, "contrastingPixelCount: image has zero size")

    let data = try #require(cgImage.dataProvider?.data, "contrastingPixelCount: CGImage has no data provider")
    let ptr = try #require(CFDataGetBytePtr(data), "contrastingPixelCount: could not read CGImage bytes")
    let bytesPerPixel = cgImage.bitsPerPixel / 8
    let bytesPerRow = cgImage.bytesPerRow
    let rgb = try rgbByteOffsets(for: cgImage)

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
            let r = ptr[offset + rgb.r]
            let g = ptr[offset + rgb.g]
            let b = ptr[offset + rgb.b]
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

private func rgbByteOffsets(for cgImage: CGImage) throws -> (r: Int, g: Int, b: Int) {
    let alpha = cgImage.alphaInfo
    let byteOrder = cgImage.bitmapInfo.rawValue & CGBitmapInfo.byteOrderMask.rawValue
    let little = CGBitmapInfo.byteOrder32Little.rawValue
    let big = CGBitmapInfo.byteOrder32Big.rawValue

    switch (byteOrder, alpha) {
    case (little, .premultipliedFirst), (little, .first), (little, .noneSkipFirst):
        return (r: 2, g: 1, b: 0)
    case (little, .premultipliedLast), (little, .last), (little, .noneSkipLast):
        return (r: 0, g: 1, b: 2)
    case (big, .premultipliedFirst), (big, .first), (big, .noneSkipFirst):
        return (r: 1, g: 2, b: 3)
    case (big, .premultipliedLast), (big, .last), (big, .noneSkipLast):
        return (r: 3, g: 2, b: 1)
    case (0, .premultipliedFirst), (0, .first), (0, .noneSkipFirst):
        return (r: 2, g: 1, b: 0)
    case (0, .premultipliedLast), (0, .last), (0, .noneSkipLast):
        return (r: 0, g: 1, b: 2)
    default:
        try #require(
            false,
            "contrastingPixelCount: unsupported 32-bit layout alphaInfo=\(alpha.rawValue) bitmapInfo=\(cgImage.bitmapInfo.rawValue)"
        )
        return (r: 0, g: 1, b: 2)
    }
}

private extension CGRect {
    func subtracting(_ other: CGRect) -> CGRect {
        guard intersects(other) else { return self }
        if other.contains(self) { return .null }
        if minX < other.minX {
            return CGRect(x: minX, y: minY, width: other.minX - minX, height: height)
        }
        if maxX > other.maxX {
            return CGRect(x: other.maxX, y: minY, width: maxX - other.maxX, height: height)
        }
        if minY < other.minY {
            return CGRect(x: minX, y: minY, width: width, height: other.minY - minY)
        }
        if maxY > other.maxY {
            return CGRect(x: minX, y: other.maxY, width: width, height: maxY - other.maxY)
        }
        return self
    }
}

private enum SafeAreaLog {
    static var directory: URL { FileManager.default.temporaryDirectory }

    static var url: URL {
        directory.appendingPathComponent("duo-safe-area-measurements.txt")
    }

    static func clear() {
        try? FileManager.default.removeItem(at: url)
    }

    static func append(_ line: String) {
        let data = Data((line + "\n").utf8)
        if FileManager.default.fileExists(atPath: url.path) {
            if let handle = try? FileHandle(forWritingTo: url) {
                defer { try? handle.close() }
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
            }
        } else {
            try? data.write(to: url)
        }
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
