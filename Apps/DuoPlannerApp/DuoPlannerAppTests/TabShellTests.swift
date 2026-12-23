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
            rootView: TabPlaceholderView(tab: tab).environment(\.dynamicTypeSize, .accessibility3)
        )
        window.rootViewController = host
        window.makeKeyAndVisible()
        window.frame = CGRect(x: 0, y: 0, width: 390, height: scene.coordinateSpace.bounds.height)
        defer { window.isHidden = true }
        window.layoutIfNeeded()

        let traits = UITraitCollection(preferredContentSizeCategory: .accessibilityExtraLarge)
        let insets = host.view.safeAreaInsets
        let available = 390 - 2 * 20 - insets.left - insets.right
        let bodyFont = UIFont.preferredFont(forTextStyle: .body, compatibleWith: traits)
        let titleBase = UIFont.preferredFont(forTextStyle: .title1, compatibleWith: traits)
        let titleFont = titleBase.fontDescriptor.withSymbolicTraits(.traitBold).map { UIFont(descriptor: $0, size: 0) } ?? titleBase

        for (text, font) in [(tab.title, titleFont), (TabPlaceholderView.copy(for: tab), bodyFont)] {
            _ = await waitUntil { findAccessibilityElement(in: window) { $0.accessibilityLabel == text } != nil }
            let element = try #require(findAccessibilityElement(in: window) { $0.accessibilityLabel == text }, "\(text) not found")
            let needed = (text as NSString).boundingRect(
                with: CGSize(width: available, height: .greatestFiniteMagnitude),
                options: .usesLineFragmentOrigin,
                attributes: [.font: font],
                context: nil
            )
            let frame = element.accessibilityFrame
            print("[ax3] \(tab.rawValue) '\(text)' frame=\(frame) needed=\(needed.size) available=\(available)")
            #expect(frame.width <= available + 1)
            #expect(frame.height >= needed.height - font.lineHeight / 2)
        }
    }

    @Test func verticalTabBarIsIncludedInShellSafeAreaInsets() async throws {
        let shell = try HostedShell()
        defer { shell.close() }
        shell.router.selectedTab = .goals
        #expect(await shell.waitForVisibleTab(.goals))

        var sideBarObserved = false
        let poses: [(String, UIInterfaceOrientationMask)] = [("landscape", .landscape), ("portrait", .portrait)]
        for (name, mask) in poses {
            shell.window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            shell.scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { error in
                print("[safe-area] requestGeometryUpdate(\(name)) error: \(error)")
            }
            let rotated = await waitUntil {
                let size = shell.window.bounds.size
                return name == "landscape" ? size.width > size.height : size.height > size.width
            }
            try await Task.sleep(for: .milliseconds(500))
            shell.window.layoutIfNeeded()
            #expect(rotated, "window did not reach \(name)")

            let contentView = shell.tabBarController?.selectedViewController?.view ?? shell.window.rootViewController?.view
            let measuredView = try #require(contentView)
            let insets = measuredView.safeAreaInsets
            let safeRect = measuredView.convert(measuredView.bounds.inset(by: insets), to: shell.window)
            let bar = shell.tabBarFrame()
            let vertical = bar.map { $0.height > $0.width } ?? false
            let edge = bar.map { vertical ? ($0.midX < shell.window.bounds.midX ? "left" : "right") : "bottom" } ?? "none"
            print("""
                [safe-area] pose=\(name) orientation=\(orientationName(shell.scene.effectiveGeometry.interfaceOrientation)) \
                window=\(shell.window.bounds.size) barEdge=\(edge) barFrame=\(bar.map { "\($0)" } ?? "nil") \
                insets(top=\(insets.top) left=\(insets.left) bottom=\(insets.bottom) right=\(insets.right)) \
                windowInsets=\(shell.window.safeAreaInsets)
                """)

            if let bar {
                #expect(!safeRect.insetBy(dx: 0.5, dy: 0.5).intersects(bar), "\(name): tab bar overlaps the shell safe area")
            }
            if vertical {
                sideBarObserved = true
                let barOnLeft = edge == "left"
                #expect(barOnLeft ? insets.left > insets.right : insets.right > insets.left)
            }
            if let content = shell.accessibilityElement(identifier: "tab-goals") {
                let frame = shell.window.convert(content.accessibilityFrame, from: shell.window.screen.coordinateSpace)
                #expect(safeRect.insetBy(dx: -0.5, dy: -0.5).contains(frame), "\(name): content \(frame) outside \(safeRect)")
            }
        }
        if !sideBarObserved { print("[safe-area] side bar not observed") }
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

    func visibleTabIdentifiers() -> Set<String> {
        Set(accessibilityIdentifiers(in: window).filter { $0.hasPrefix("tab-") })
    }

    func waitForVisibleTab(_ tab: PlannerTab) async -> Bool {
        await waitUntil {
            self.router.selectedTab == tab && self.visibleTabIdentifiers().contains("tab-\(tab.rawValue)")
        }
    }

    func accessibilityElement(identifier: String) -> NSObject? {
        findAccessibilityElement(in: window) {
            ($0 as? UIAccessibilityIdentification)?.accessibilityIdentifier == identifier
        }
    }

    func tabBarItemViews() -> [PlannerTab: UIView] {
        var found: [PlannerTab: UIView] = [:]
        var pending: [UIView] = [window]
        while let view = pending.popLast() {
            guard !view.isHidden, view.alpha > 0 else { continue }
            if let tab = PlannerTab.allCases.first(where: { $0.title == view.accessibilityLabel }), found[tab] == nil {
                found[tab] = view
            }
            pending += view.subviews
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
private func findAccessibilityElement(in window: UIWindow, where matches: (NSObject) -> Bool) -> NSObject? {
    var result: NSObject?
    visitVisibleAccessibilityTree(of: window) { element in
        if result == nil, matches(element) { result = element }
    }
    return result
}

@MainActor
private func accessibilityIdentifiers(in window: UIWindow) -> [String] {
    var ids: [String] = []
    visitVisibleAccessibilityTree(of: window) { element in
        if let id = (element as? UIAccessibilityIdentification)?.accessibilityIdentifier, !id.isEmpty { ids.append(id) }
    }
    return ids
}

@MainActor
private func visitVisibleAccessibilityTree(of window: UIWindow, _ visit: (NSObject) -> Void) {
    var seen = Set<ObjectIdentifier>()
    var pending: [NSObject] = [window]
    while let element = pending.popLast() {
        guard seen.insert(ObjectIdentifier(element)).inserted else { continue }
        if let view = element as? UIView {
            guard !view.isHidden, view.alpha > 0, view === window || view.window === window else { continue }
            pending += view.subviews
        } else if !element.accessibilityFrame.intersects(window.screen.bounds) {
            continue
        }
        visit(element)
        if let children = element.accessibilityElements {
            pending += children.compactMap { $0 as? NSObject }
        }
        let count = element.accessibilityElementCount()
        if count != NSNotFound, count > 0, count < 10_000 {
            pending += (0..<count).compactMap { element.accessibilityElement(at: $0) as? NSObject }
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
