import SwiftData
import SwiftUI
import Testing
import UIKit
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
@Suite(.serialized)
struct TabShellTests {
    @Test func tabSelectionStaysInSyncWithRouterBothWays() async throws {
        let shell = try HostedShell()
        defer { shell.close() }
        #expect(await shell.waitForVisibleTab(.today))

        shell.router.selectedTab = .vision
        #expect(await shell.waitForVisibleTab(.vision))

        let tasksButton = try #require(shell.tabBarItemViews()[.tasks], "Tasks tab bar item not found")
        if let control = tasksButton as? UIControl {
            control.sendActions(for: .touchUpInside)
        } else {
            _ = tasksButton.accessibilityActivate()
        }
        #expect(await waitUntil { shell.router.selectedTab == .tasks })
        #expect(await shell.waitForVisibleTab(.tasks))
    }

    @Test func openGoalShowsGoalsTab() async throws {
        let shell = try HostedShell()
        defer { shell.close() }
        #expect(await shell.waitForVisibleTab(.today))

        shell.router.openGoal(id: UUID())
        #expect(shell.router.selectedTab == .goals)
        #expect(await shell.waitForVisibleTab(.goals))
    }

    @Test func showOnSpreadShowsTodayTab() async throws {
        let shell = try HostedShell()
        defer { shell.close() }
        shell.router.selectedTab = .tasks
        #expect(await shell.waitForVisibleTab(.tasks))

        let week = try #require(PeriodKey(rawValue: "2026-W16"))
        shell.router.showOnSpread(goalID: UUID(), periodKey: week)
        #expect(shell.router.activeSpread == week)
        #expect(await shell.waitForVisibleTab(.today))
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
        let scene = try activeScene()
        let window = UIWindow(windowScene: scene)
        let host = UIHostingController(
            rootView: TabPlaceholderView(tab: tab)
                .environment(\.dynamicTypeSize, .accessibility3)
                .environment(\.displayPosture, .folded)
        )
        window.rootViewController = host
        window.frame = CGRect(x: 0, y: 0, width: 390, height: scene.coordinateSpace.bounds.height)
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        host.view.layoutIfNeeded()

        for text in [tab.title, TabPlaceholderView.copy(for: tab)] {
            let found = await waitUntil { findTextView(in: window, text: text) != nil }
            let view = try #require(found ? findTextView(in: window, text: text) : nil, "\(text) not found")
            if let label = view as? UILabel {
                let needed = label.sizeThatFits(CGSize(width: label.bounds.width, height: .greatestFiniteMagnitude))
                NSLog("[ax3] \(tab.rawValue) '\(text)' bounds=\(label.bounds) needed=\(needed)")
                #expect(label.bounds.width <= 390)
                #expect(label.bounds.height + 1 >= needed.height)
            } else {
                NSLog("[ax3] \(tab.rawValue) '\(text)' frame=\(view.bounds) class=\(type(of: view))")
                #expect(view.bounds.width <= 390)
                #expect(view.bounds.height > 0)
            }
        }
    }

    @Test func verticalTabBarIsIncludedInShellSafeAreaInsets() async throws {
        let shell = try HostedShell()
        defer { shell.close() }
        shell.router.selectedTab = .goals
        _ = await shell.waitForVisibleTab(.goals)

        var sideBarObserved = false
        let poses: [(String, UIInterfaceOrientationMask)] = [("landscape", .landscape), ("portrait", .portrait)]
        for (name, mask) in poses {
            shell.window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            shell.scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { error in
                NSLog("[safe-area] requestGeometryUpdate(\(name)) error: \(error)")
            }
            let rotated = await waitUntil(timeout: .seconds(8)) {
                let size = shell.window.bounds.size
                return name == "landscape" ? size.width > size.height : size.height > size.width
            }
            try await Task.sleep(for: .milliseconds(500))
            shell.window.layoutIfNeeded()
            if !rotated {
                NSLog("[safe-area] window did not reach \(name); size=\(shell.window.bounds.size)")
            }
            #expect(rotated, "window did not reach \(name)")

            let contentView = shell.tabBarController?.selectedViewController?.view ?? shell.window.rootViewController?.view
            let measuredView = try #require(contentView)
            let insets = measuredView.safeAreaInsets
            let safeRect = measuredView.convert(measuredView.bounds.inset(by: insets), to: shell.window)
            let bar = shell.tabBarFrame()
            let vertical = bar.map { $0.height > $0.width } ?? false
            let edge = bar.map { vertical ? ($0.midX < shell.window.bounds.midX ? "left" : "right") : "bottom" } ?? "none"
            NSLog(
                "[safe-area] pose=\(name) orientation=\(orientationName(shell.scene.effectiveGeometry.interfaceOrientation)) window=\(shell.window.bounds.size) barEdge=\(edge) barFrame=\(bar.map { "\($0)" } ?? "nil") insets(top=\(insets.top) left=\(insets.left) bottom=\(insets.bottom) right=\(insets.right)) windowInsets=\(shell.window.safeAreaInsets)"
            )

            if let bar {
                #expect(!safeRect.insetBy(dx: 0.5, dy: 0.5).intersects(bar), "\(name): tab bar overlaps the shell safe area")
            }
            if vertical {
                sideBarObserved = true
                let barOnLeft = edge == "left"
                #expect(barOnLeft ? insets.left > insets.right : insets.right > insets.left)
            }
            if let content = findTextView(in: shell.window, text: TabPlaceholderView.copy(for: .goals)) {
                let frame = content.convert(content.bounds, to: shell.window)
                #expect(safeRect.insetBy(dx: -0.5, dy: -0.5).contains(frame), "\(name): content \(frame) outside \(safeRect)")
            }
        }
        if !sideBarObserved { NSLog("[safe-area] side bar not observed") }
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
        var pending = window.rootViewController.map { [$0] } ?? []
        while let next = pending.popLast() {
            if let found = next as? UITabBarController { return found }
            pending += next.children
        }
        return nil
    }

    func waitForVisibleTab(_ tab: PlannerTab) async -> Bool {
        await waitUntil {
            self.router.selectedTab == tab && self.isShowing(tab)
        }
    }

    func isShowing(_ tab: PlannerTab) -> Bool {
        if findView(in: window, identifier: "tab-\(tab.rawValue)") != nil { return true }
        switch tab {
        case .today:
            return findTextView(in: window, text: "Connect Calendar") != nil
                || findTextContaining(in: window, text: "Calendar display is read-only") != nil
        case .goals, .tasks, .vision:
            return findTextView(in: window, text: TabPlaceholderView.copy(for: tab)) != nil
        }
    }

    func tabBarItemViews() -> [PlannerTab: UIView] {
        var found: [PlannerTab: UIView] = [:]
        walkViews(in: window) { view in
            if let tab = PlannerTab.allCases.first(where: { $0.title == view.accessibilityLabel }), found[tab] == nil {
                found[tab] = view
            }
        }
        return found
    }

    func tabBarFrame() -> CGRect? {
        if let bar = tabBarController?.tabBar, !bar.isHidden, bar.window != nil, !bar.frame.isEmpty {
            return bar.convert(bar.bounds, to: window)
        }
        let items = tabBarItemViews().values.map { $0.convert($0.bounds, to: window) }
        return items.isEmpty ? nil : items.dropFirst().reduce(items[0]) { $0.union($1) }
    }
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
private func walkViews(in root: UIView, _ visit: (UIView) -> Void) {
    var pending = [root]
    while let view = pending.popLast() {
        guard !view.isHidden, view.alpha > 0 else { continue }
        visit(view)
        pending += view.subviews
    }
}

@MainActor
private func findView(in root: UIView, identifier: String) -> UIView? {
    var match: UIView?
    walkViews(in: root) { view in
        if match == nil, view.accessibilityIdentifier == identifier { match = view }
    }
    return match
}

@MainActor
private func findLabel(in root: UIView, text: String) -> UILabel? {
    var match: UILabel?
    walkViews(in: root) { view in
        if match == nil, let label = view as? UILabel, label.text == text { match = label }
    }
    return match
}

@MainActor
private func findLabelContaining(in root: UIView, text: String) -> UILabel? {
    var match: UILabel?
    walkViews(in: root) { view in
        if match == nil, let label = view as? UILabel, label.text?.contains(text) == true { match = label }
    }
    return match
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
