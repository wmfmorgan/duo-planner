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

            #expect(!safeRect.insetBy(dx: 0.5, dy: 0.5).intersects(bar), "\(name): tab bar overlaps the shell safe area")
            if vertical {
                sideBarObserved = true
                #expect(edge == "left" ? insets.left > insets.right : insets.right > insets.left)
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

private enum SafeAreaLog {
    static var url: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("duo-safe-area-measurements.txt")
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
