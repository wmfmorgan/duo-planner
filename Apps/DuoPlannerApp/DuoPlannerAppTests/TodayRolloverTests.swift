import SwiftData
import SwiftUI
import Testing
import UIKit
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
@Suite(.serialized)
struct TodayRolloverTests {
    @Test func rolloverCopyUsesSingularAndPluralSummaries() {
        #expect(TodayRolloverCopy.header(3) == "Rollover (3)")
        #expect(TodayRolloverCopy.summary(1) == "1 unfinished goal rolled over")
        #expect(TodayRolloverCopy.summary(3) == "3 unfinished goals rolled over")
    }

    @Test func dayRefreshAdvancesPeriodAndKeepsNextMidnight() throws {
        let zone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        let evening = try #require(ISO8601DateFormatter().date(from: "2026-04-15T06:30:00Z"))
        #expect(TodayDayRefresh.period(now: evening, timeZone: zone).rawValue == "2026-04-14")
        let midnight = try #require(TodayDayRefresh.nextMidnight(after: evening, timeZone: zone))
        #expect(TodayDayRefresh.period(now: midnight, timeZone: zone).rawValue == "2026-04-15")
        let after = midnight.addingTimeInterval(60)
        #expect(TodayDayRefresh.period(now: after, timeZone: zone).rawValue == "2026-04-15")
    }

    @Test func bannerTokensMatchUXLock() {
        #expect(TodayRolloverInk.bannerFill == Color(red: 0xFE / 255, green: 0xF3 / 255, blue: 0xC7 / 255))
        #expect(TodayRolloverInk.bannerBorder == Color(red: 0xFD / 255, green: 0xE6 / 255, blue: 0x8A / 255))
        #expect(TodayRolloverInk.primary == Color(red: 0x1C / 255, green: 0x19 / 255, blue: 0x17 / 255))
        #expect(TodayRolloverInk.secondary == Color(red: 0x57 / 255, green: 0x53 / 255, blue: 0x4E / 255))
    }

    @Test func twoPaneBannerSitsAboveQuickAddWithLockedSpacing() async throws {
        let fixture = try await makeRolloverFixture(
            size: CGSize(width: 951, height: 669),
            posture: unfoldedLayout(size: CGSize(width: 951, height: 669), division: nil)
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-banner"))
        #expect(await fixture.waitUntilIdentifier("today-quick-add"))
        #expect(await fixture.waitUntilIdentifier("today-rollover-count"))
        let banner = try #require(fixture.measuredFrame("today-rollover-banner"))
        let quickAdd = try #require(fixture.measuredFrame("today-quick-add"))
        #expect(abs((quickAdd.minY - banner.maxY) - 12) <= 1)
        #expect(banner.height >= 16 + 16)
        let count = try #require(fixture.measuredFrame("today-rollover-count"))
        let layout = DisplayPosture.spreadLayout(contentBounds: CGRect(origin: .zero, size: fixture.size), division: nil)
        #expect(count.maxX <= layout.second.maxX - 24 + 1)
        #expect(count.minX >= layout.gutter.maxX)
        try assertStaticVoiceOver(fixture.host, identifier: "today-rollover-count", label: "2 unfinished goals rolled over")
        try assertStaticVoiceOver(fixture.host, identifier: "today-rollover-banner", label: "2 unfinished goals rolled over")
        try assertBannerChrome(fixture.host)
    }

    @Test func verticalFoldKeepsRolloverOnRightPaneTrailingEdge() async throws {
        let size = CGSize(width: 951, height: 669)
        let division = CGRect(x: 360, y: 0, width: 20, height: 669)
        let fixture = try await makeRolloverFixture(size: size, posture: unfoldedLayout(size: size, division: division))
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-count"))
        let count = try #require(fixture.measuredFrame("today-rollover-count"))
        let layout = DisplayPosture.spreadLayout(contentBounds: CGRect(origin: .zero, size: size), division: division)
        #expect(count.maxX <= layout.second.maxX - 24 + 1)
        #expect(count.minX >= layout.gutter.maxX)
        #expect(count.maxX <= layout.gutter.maxX + layout.second.width)
    }

    @Test func horizontalFoldPutsRolloverOnHeaderAndBannerInLowerPane() async throws {
        let size = CGSize(width: 669, height: 951)
        let division = CGRect(x: 0, y: 360, width: 669, height: 20)
        let fixture = try await makeRolloverFixture(size: size, posture: unfoldedLayout(size: size, division: division))
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-count"))
        #expect(await fixture.waitUntilIdentifier("today-rollover-banner"))
        let count = try #require(fixture.measuredFrame("today-rollover-count"))
        let banner = try #require(fixture.measuredFrame("today-rollover-banner"))
        let layout = DisplayPosture.spreadLayout(contentBounds: CGRect(origin: .zero, size: size), division: division)
        #expect(count.maxY <= layout.first.maxY + 1)
        #expect(count.maxX <= layout.first.maxX - 24 + 1)
        #expect(banner.minY >= layout.second.minY - 1)
    }

    @Test func onePaneShowsHeaderCountAndHidesBanner() async throws {
        let fixture = try await makeRolloverFixture(size: CGSize(width: 390, height: 844), posture: .folded)
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-count"))
        #expect(await fixture.waitUntilIdentifier("today-quick-add"))
        #expect(fixture.measuredFrame("today-rollover-banner") == nil)
        let count = try #require(fixture.measuredFrame("today-rollover-count"))
        #expect(count.maxX <= fixture.size.width - 20 + 1)
    }

    @Test func accessibilitySideBySidePutsCountInRightPaneScroll() async throws {
        let size = CGSize(width: 951, height: 669)
        let fixture = try await makeRolloverFixture(
            size: size,
            posture: unfoldedLayout(size: size, division: nil),
            typeSize: .accessibility3
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-count"))
        #expect(await fixture.waitUntilIdentifier("today-rollover-banner"))
        let count = try #require(fixture.measuredFrame("today-rollover-count"))
        let banner = try #require(fixture.measuredFrame("today-rollover-banner"))
        let layout = DisplayPosture.spreadLayout(contentBounds: CGRect(origin: .zero, size: size), division: nil)
        #expect(count.minX >= layout.second.minX - 1)
        #expect(count.maxX <= layout.second.maxX - 24 + 1)
        #expect(count.maxY <= banner.minY + 1)
        #expect(countAccessibilityViews(in: fixture.host.window, identifier: "today-rollover-count") == 1)
        let leftPaneCount = countAccessibilityViews(
            in: fixture.host.window,
            identifier: "today-rollover-count",
            maxX: layout.gutter.minX
        )
        #expect(leftPaneCount == 0)
    }

    @Test func accessibilityOnePanePutsCountOnItsOwnLineUnderTheDate() async throws {
        let fixture = try await makeRolloverFixture(
            size: CGSize(width: 390, height: 844),
            posture: .folded,
            typeSize: .accessibility3
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-count"))
        #expect(await fixture.waitUntilIdentifier("today-date"))
        let count = try #require(fixture.measuredFrame("today-rollover-count"))
        let date = try #require(fixture.measuredFrame("today-date"))
        #expect(count.minY >= date.maxY - 1)
        #expect(abs(count.minX - 20) <= 2)
        #expect(fixture.measuredFrame("today-rollover-banner") == nil)
    }

    @Test func zeroPendingHidesHeaderAndBanner() async throws {
        let fixture = try await makeRolloverFixture(
            size: CGSize(width: 951, height: 669),
            posture: unfoldedLayout(size: CGSize(width: 951, height: 669), division: nil),
            pending: 0
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-quick-add"))
        #expect(fixture.measuredFrame("today-rollover-count") == nil)
        #expect(fixture.measuredFrame("today-rollover-banner") == nil)
    }

    @Test func markingListedGoalsDoneDropsCountAndHidesChrome() async throws {
        let fixture = try await makeRolloverFixture(
            size: CGSize(width: 951, height: 669),
            posture: unfoldedLayout(size: CGSize(width: 951, height: 669), division: nil)
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-banner"))
        for goal in fixture.session.goals {
            await fixture.session.setStatus(goal, to: .done, period: fixture.day)
        }
        #expect(fixture.session.pendingReviewCount == 0)
        let hidden = await waitUntil {
            fixture.frames.values["today-rollover-banner"] == nil
                && fixture.frames.values["today-rollover-count"] == nil
        }
        #expect(hidden)
    }

    @Test func hostedShellDayChangeKeepsTabAndUpdatesToday() async throws {
        let start = try #require(ISO8601DateFormatter().date(from: "2026-04-15T18:00:00Z"))
        let clock = ClockBox(start)
        let router = PlannerRouter(activeSpread: PeriodKey.day(containing: start, timeZone: .gmt))
        let schema = Schema(versionedSchema: DuoPlannerSchemaV3.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, migrationPlan: DuoPlannerMigrationPlan.self, configurations: config)
        let scene = try activeScene()
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(
            rootView: RootShellView(router: router, clock: { clock.now }, timeZone: .gmt).modelContainer(container)
        )
        window.makeKeyAndVisible()
        defer {
            window.isHidden = true
            window.rootViewController = nil
        }
        router.selectedTab = .today
        clock.now = try #require(ISO8601DateFormatter().date(from: "2026-04-16T01:00:00Z"))
        NotificationCenter.default.post(name: UIApplication.significantTimeChangeNotification, object: nil)
        let advanced = await waitUntil {
            PeriodKey.day(containing: clock.now, timeZone: .gmt).rawValue == "2026-04-16"
                && router.selectedTab == .today
        }
        #expect(advanced)
        #expect(router.selectedTab == .today)
    }
}

@MainActor
private final class ClockBox {
    var now: Date
    init(_ now: Date) { self.now = now }
}

@MainActor
private struct RolloverFixture {
    var host: HostedTodaySpread
    var session: SpreadSession
    var frames: RolloverFrameBox
    var size: CGSize
    var day: PeriodKey
    func waitUntilIdentifier(_ identifier: String) async -> Bool {
        await waitUntil { self.frames.values[identifier] != nil }
    }
    func measuredFrame(_ identifier: String) -> CGRect? { frames.values[identifier] }
}

@MainActor
private final class RolloverFrameBox {
    var values: [String: CGRect] = [:]
}

@MainActor
private func makeRolloverFixture(
    size: CGSize,
    posture: DisplayPosture,
    typeSize: DynamicTypeSize = .large,
    pending: Int = 2
) async throws -> RolloverFixture {
    let day = try #require(PeriodKey(rawValue: "2026-04-15"))
    let schema = Schema(versionedSchema: DuoPlannerSchemaV3.self)
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    let container = try ModelContainer(for: schema, migrationPlan: DuoPlannerMigrationPlan.self, configurations: config)
    let repo = SwiftDataGoalRepository(context: container.mainContext)
    if pending > 0 {
        for index in 0..<pending {
            var goal = Goal(title: "Rolled \(index)", periodKey: day, status: .doing, sortOrder: index)
            goal.rolloverReviewDay = day
            try await repo.save(goal)
        }
    }
    let session = SpreadSession(repository: repo, calendar: StubCalendarEventProvider(status: .denied))
    await session.load(period: day)
    let frames = RolloverFrameBox()
    let router = PlannerRouter(activeSpread: day)
    let host = try HostedTodaySpread(size: size) {
        TodaySpreadView(period: day, router: router, session: session) {
            Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
        } right: {
            TodayGoalsTasksPane(
                period: day,
                session: session,
                taskRepository: SwiftDataTaskRepository(context: container.mainContext)
            )
        }
        .onPreferenceChange(TodayFramePreferenceKey.self) { frames.values = $0 }
        .environment(\.displayPosture, posture)
        .environment(\.dynamicTypeSize, typeSize)
    }
    return RolloverFixture(host: host, session: session, frames: frames, size: size, day: day)
}

@MainActor
private func assertStaticVoiceOver(_ host: HostedTodaySpread, identifier: String, label: String) throws {
    let node = try #require(findAccessibilityNode(in: host.window, identifier: identifier))
    #expect(node.label == label)
    #expect(node.traits.contains(.staticText))
    #expect(!node.traits.contains(.button))
}

@MainActor
private func assertBannerChrome(_ host: HostedTodaySpread) throws {
    let node = try #require(findAccessibilityNode(in: host.window, identifier: "today-rollover-banner"))
    #expect(node.frameInWindow.width > 0)
}

private struct HostedAccessibilityNode {
    var identifier: String?
    var label: String?
    var traits: UIAccessibilityTraits
    var frameInWindow: CGRect
}

@MainActor
private func findAccessibilityNode(in root: UIView, identifier: String) -> HostedAccessibilityNode? {
    hostedAccessibilityNodes(in: root).first { $0.identifier == identifier }
}

@MainActor
private func countAccessibilityViews(in root: UIView, identifier: String, maxX: CGFloat? = nil) -> Int {
    hostedAccessibilityNodes(in: root).filter { node in
        guard node.identifier == identifier else { return false }
        if let maxX { return node.frameInWindow.maxX <= maxX + 1 }
        return true
    }.count
}

@MainActor
private func hostedAccessibilityNodes(in root: UIView) -> [HostedAccessibilityNode] {
    var seen: Set<ObjectIdentifier> = []
    var nodes: [HostedAccessibilityNode] = []
    collectAccessibilityNodes(from: root, window: root.window, seen: &seen, into: &nodes)
    return nodes
}

@MainActor
private func collectAccessibilityNodes(
    from object: Any,
    window: UIWindow?,
    seen: inout Set<ObjectIdentifier>,
    into nodes: inout [HostedAccessibilityNode]
) {
    guard let node = object as? NSObject else { return }
    let id = ObjectIdentifier(node)
    guard seen.insert(id).inserted else { return }
    let identifier = accessibilityIdentifier(of: node)
    if identifier != nil || node.isAccessibilityElement {
        nodes.append(
            HostedAccessibilityNode(
                identifier: identifier,
                label: node.accessibilityLabel,
                traits: node.accessibilityTraits,
                frameInWindow: accessibilityFrameInWindow(node, window: window)
            )
        )
    }
    if let view = node as? UIView {
        for child in view.subviews {
            collectAccessibilityNodes(from: child, window: window, seen: &seen, into: &nodes)
        }
    }
    if let elements = node.accessibilityElements {
        for element in elements {
            collectAccessibilityNodes(from: element, window: window, seen: &seen, into: &nodes)
        }
    }
    let count = node.accessibilityElementCount()
    if count != NSNotFound, count > 0 {
        for index in 0..<count {
            if let element = node.accessibilityElement(at: index) {
                collectAccessibilityNodes(from: element, window: window, seen: &seen, into: &nodes)
            }
        }
    }
}

@MainActor
private func accessibilityIdentifier(of node: NSObject) -> String? {
    if let identified = node as? UIAccessibilityIdentification,
       let identifier = identified.accessibilityIdentifier {
        return identifier
    }
    let selector = NSSelectorFromString("accessibilityIdentifier")
    guard node.responds(to: selector) else { return nil }
    return node.value(forKey: "accessibilityIdentifier") as? String
}

@MainActor
private func accessibilityFrameInWindow(_ node: NSObject, window: UIWindow?) -> CGRect {
    if let view = node as? UIView {
        return view.convert(view.bounds, to: window)
    }
    guard let window else { return node.accessibilityFrame }
    return window.convert(node.accessibilityFrame, from: window.screen.coordinateSpace)
}
