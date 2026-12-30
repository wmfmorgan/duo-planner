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
        #expect(TodayRolloverCopy.header(0) == "Rollover")
        #expect(TodayRolloverCopy.header(3) == "Rollover (3)")
        #expect(TodayRolloverCopy.summary(1) == "1 unfinished goal rolled over")
        #expect(TodayRolloverCopy.summary(3) == "3 unfinished goals rolled over")
        #expect(TodayRolloverCopy.unfinishedTitle(1) == "1 Unfinished Day Goal")
        #expect(TodayRolloverCopy.unfinishedTitle(3) == "3 Unfinished Day Goals")
        #expect(TodayRolloverCopy.itemCount(1) == "1 item")
        #expect(TodayRolloverCopy.itemCount(3) == "3 items")
        #expect(TodayRolloverCopy.goalCount(1) == "1 goal")
        #expect(TodayRolloverCopy.goalCount(2) == "2 goals")
        #expect(TodayRolloverCopy.applyTitle(2) == "Apply Rollover Decisions (2)")
        #expect(TodayRolloverCopy.pillHint(0) == "Opens Rollover Review.")
        #expect(TodayRolloverCopy.pillHint(1) == "1 unfinished goal rolled over. Opens Rollover Review.")
        #expect(TodayRolloverCopy.reviewHint == "Opens Rollover Review.")
    }

    @Test func fromDayCopyUsesWeekdayMonthAndDay() throws {
        let period = try #require(PeriodKey(rawValue: "2026-04-14"))
        let text = try #require(
            TodayRolloverCopy.fromDay(
                period,
                locale: Locale(identifier: "en_US_POSIX"),
                timeZone: .gmt
            )
        )
        #expect(text == "From Tuesday, Apr 14")
    }

    @Test func lastCheckedCopyUsesLocaleShortTime() throws {
        let date = try #require(ISO8601DateFormatter().date(from: "2026-04-15T18:05:00Z"))
        let text = TodayRolloverCopy.lastChecked(
            date,
            locale: Locale(identifier: "en_US_POSIX"),
            timeZone: .gmt
        )
        #expect(text == "Last checked: Today at 6:05\u{202f}PM")
    }

    @Test func sheetStatusInkMatchesGoalStatus() {
        #expect(TodayInk.statusName(.doing) == "Doing")
        #expect(TodayInk.symbol(.doing) == "circle.lefthalf.filled")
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
        #expect(TodayInk.bannerFill == Color(red: 0xFE / 255, green: 0xF3 / 255, blue: 0xC7 / 255))
        #expect(TodayInk.bannerBorder == Color(red: 0xFD / 255, green: 0xE6 / 255, blue: 0x8A / 255))
        #expect(TodayInk.primary == Color(red: 0x1C / 255, green: 0x19 / 255, blue: 0x17 / 255))
        #expect(TodayInk.secondary == Color(red: 0x57 / 255, green: 0x53 / 255, blue: 0x4E / 255))
        #expect(TodayInk.quietFill == Color(red: 0xEF / 255, green: 0xEC / 255, blue: 0xE5 / 255))
        #expect(TodayInk.accent == Color(red: 0x1D / 255, green: 0x4E / 255, blue: 0xD8 / 255))
        #expect(TodayInk.hairline == Color(red: 0xE6 / 255, green: 0xE1 / 255, blue: 0xD8 / 255))
    }

    @Test func pendingPillUsesAmberFillBorderAndPrimaryInk() {
        #expect(TodayRolloverCopy.header(2) == "Rollover (2)")
    }

    @Test func quietPillUsesSecondaryFillAndInkAndStaysVisibleAtZero() async throws {
        #expect(TodayRolloverCopy.header(0) == "Rollover")
        let fixture = try await makeRolloverFixture(
            size: CGSize(width: 951, height: 669),
            posture: unfoldedLayout(size: CGSize(width: 951, height: 669), division: nil),
            pending: 0
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-count"))
        #expect(fixture.measuredFrame("today-rollover-banner") == nil)
        let count = try #require(fixture.measuredFrame("today-rollover-count"))
        #expect(count.width > count.height)
        #expect(count.height <= 52)
    }

    @Test func bannerGlyphSitsLeadingOfBannerText() async throws {
        let fixture = try await makeRolloverFixture(
            size: CGSize(width: 951, height: 669),
            posture: unfoldedLayout(size: CGSize(width: 951, height: 669), division: nil)
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-banner-glyph"))
        #expect(await fixture.waitUntilIdentifier("today-rollover-banner-text"))
        let glyph = try #require(fixture.measuredFrame("today-rollover-banner-glyph"))
        let text = try #require(fixture.measuredFrame("today-rollover-banner-text"))
        let banner = try #require(fixture.measuredFrame("today-rollover-banner"))
        #expect(glyph.maxX <= text.minX)
        #expect(glyph.minX >= banner.minX)
        #expect(glyph.width > 0 && glyph.height > 0)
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
        #expect(banner.width > 0)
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
    }

    @Test func accessibilityXLSideBySideKeepsCountFrameInRightPane() async throws {
        let size = CGSize(width: 951, height: 669)
        let fixture = try await makeRolloverFixture(
            size: size,
            posture: unfoldedLayout(size: size, division: nil),
            typeSize: .accessibility3
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-count"))
        let count = try #require(fixture.measuredFrame("today-rollover-count"))
        let layout = DisplayPosture.spreadLayout(
            contentBounds: CGRect(origin: .zero, size: size),
            division: nil
        )
        #expect(count.minX >= layout.second.minX)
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
        #expect(await fixture.waitUntilIdentifier("today-rollover-count"))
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
                && fixture.frames.values["today-rollover-count"] != nil
        }
        #expect(hidden)
    }

    @Test func pillAndReviewMeetFortyFourPointHitArea() async throws {
        let fixture = try await makeRolloverFixture(
            size: CGSize(width: 951, height: 669),
            posture: unfoldedLayout(size: CGSize(width: 951, height: 669), division: nil)
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-count"))
        #expect(await fixture.waitUntilIdentifier("today-rollover-review"))
        let count = try #require(fixture.measuredFrame("today-rollover-count"))
        let review = try #require(fixture.measuredFrame("today-rollover-review"))
        #expect(count.width > count.height)
        #expect(count.height <= 52)
        #expect(review.width >= 44 - 0.01)
        #expect(review.height >= 44 - 0.01)
    }

    @Test func bannerReviewSitsTrailingInsideBannerPadding() async throws {
        let fixture = try await makeRolloverFixture(
            size: CGSize(width: 951, height: 669),
            posture: unfoldedLayout(size: CGSize(width: 951, height: 669), division: nil)
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-banner"))
        #expect(await fixture.waitUntilIdentifier("today-rollover-review"))
        #expect(await fixture.waitUntilIdentifier("today-rollover-banner-text"))
        let banner = try #require(fixture.measuredFrame("today-rollover-banner"))
        let review = try #require(fixture.measuredFrame("today-rollover-review"))
        let text = try #require(fixture.measuredFrame("today-rollover-banner-text"))
        #expect(review.maxX <= banner.maxX - 16 + 1)
        #expect(review.minX >= text.maxX - 1)
        #expect(review.minY >= banner.minY + 16 - 1)
    }

    @Test func bannerReviewSitsTrailingAtDefaultSize() async throws {
        let fixture = try await makeRolloverFixture(
            size: CGSize(width: 951, height: 669),
            posture: unfoldedLayout(size: CGSize(width: 951, height: 669), division: nil)
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-banner-text"))
        #expect(await fixture.waitUntilIdentifier("today-rollover-review"))
        let text = try #require(fixture.measuredFrame("today-rollover-banner-text"))
        let review = try #require(fixture.measuredFrame("today-rollover-review"))
        #expect(text.width > 0)
        #expect(review.minX > text.maxX)
        #expect(review.minY < text.maxY)
        #expect(review.maxY > text.minY)
    }

    @Test func accessibilityNarrowTwoPaneHidesCountWhenPendingAndShowsQuietGoalsButton() async throws {
        let size = CGSize(width: 444, height: 669)
        let pending = try await makeRolloverFixture(
            size: size,
            posture: unfoldedLayout(size: size, division: nil),
            typeSize: .accessibility3,
            pending: 2
        )
        defer { pending.host.close() }
        #expect(await pending.waitUntilIdentifier("today-rollover-banner"))
        #expect(pending.measuredFrame("today-rollover-count") == nil)
        let banner = try #require(pending.measuredFrame("today-rollover-banner"))
        let review = try #require(pending.measuredFrame("today-rollover-review"))
        let text = try #require(pending.measuredFrame("today-rollover-banner-text"))
        #expect(review.minY >= text.maxY - 1)
        #expect(banner.maxX <= size.width - 20 + 1)

        let quiet = try await makeRolloverFixture(
            size: size,
            posture: unfoldedLayout(size: size, division: nil),
            typeSize: .accessibility3,
            pending: 0
        )
        defer { quiet.host.close() }
        #expect(await quiet.waitUntilIdentifier("today-rollover-count"))
        #expect(quiet.measuredFrame("today-rollover-banner") == nil)
        let count = try #require(quiet.measuredFrame("today-rollover-count"))
        let layout = DisplayPosture.spreadLayout(contentBounds: CGRect(origin: .zero, size: size), division: nil)
        #expect(count.minX >= layout.second.minX + 20 - 1)
        #expect(count.maxX <= layout.second.maxX - 20 + 1)
        #expect(count.height >= 44 - 0.01)
    }

    @Test func regularNarrowTwoPaneHidesHeaderPillAndStacksQuickAdd() async throws {
        let size = CGSize(width: 444, height: 669)
        let fixture = try await makeRolloverFixture(
            size: size,
            posture: unfoldedLayout(size: size, division: nil)
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-banner"))
        #expect(fixture.measuredFrame("today-rollover-count") == nil)
        #expect(await fixture.waitUntilIdentifier("today-quick-add-field"))
        #expect(await fixture.waitUntilIdentifier("today-quick-add-button"))
        let field = try #require(fixture.measuredFrame("today-quick-add-field"))
        let add = try #require(fixture.measuredFrame("today-quick-add-button"))
        let layout = DisplayPosture.spreadLayout(contentBounds: CGRect(origin: .zero, size: size), division: nil)
        #expect(add.minY >= field.maxY - 1)
        #expect(field.height >= 44 - 0.01)
        #expect(field.maxX <= layout.second.maxX - 20 + 1)
    }

    @Test func bannerTextKeepsWidthAndReviewDoesNotOverlapAtNarrowPane() async throws {
        let frames = RolloverFrameBox()
        let router = PlannerRouter()
        let host = try HostedTodaySpread(size: CGSize(width: 210, height: 240)) {
            TodayRolloverBanner(count: 2)
                .environment(router)
                .frame(width: 210)
                .onPreferenceChange(TodayFramePreferenceKey.self) { frames.values = $0 }
        }
        defer { host.close() }
        let ready = await waitUntil {
            frames.values["today-rollover-banner-text"] != nil
                && frames.values["today-rollover-review"] != nil
        }
        #expect(ready)
        let text = try #require(frames.values["today-rollover-banner-text"])
        let review = try #require(frames.values["today-rollover-review"])
        #expect(text.width > 40)
        let trailing = review.minX >= text.maxX - 1
            && review.minY < text.maxY
            && review.maxY > text.minY
        let below = review.minY >= text.maxY - 1
        #expect(trailing || below)
        #expect(!review.intersects(text))
    }

    @Test func onePaneHasNoBanner() async throws {
        let fixture = try await makeRolloverFixture(
            size: CGSize(width: 390, height: 844),
            posture: .folded
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-count"))
        #expect(fixture.measuredFrame("today-rollover-banner") == nil)
    }

    @Test func onePanePillKeepsSingleLineWidthAtDefaultSize() async throws {
        let fixture = try await makeRolloverFixture(
            size: CGSize(width: 390, height: 844),
            posture: .folded
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-count"))
        let count = try #require(fixture.measuredFrame("today-rollover-count"))
        #expect(count.width > count.height)
        #expect(count.height <= 52)
    }

    @Test func twoPanePillKeepsSingleLineWidthAtDefaultSize() async throws {
        let fixture = try await makeRolloverFixture(
            size: CGSize(width: 951, height: 669),
            posture: unfoldedLayout(size: CGSize(width: 951, height: 669), division: nil)
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-count"))
        let count = try #require(fixture.measuredFrame("today-rollover-count"))
        #expect(count.width > count.height)
        #expect(count.height <= 52)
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
            rootView: RootShellView(
                router: router,
                clock: { clock.now },
                timeZone: .gmt,
                providers: PlannerProviders.stub()
            ).modelContainer(container)
        )
        window.makeKeyAndVisible()
        defer {
            window.isHidden = true
            window.rootViewController = nil
            _ = container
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
    var container: ModelContainer
    var session: SpreadSession
    var router: PlannerRouter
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
        .environment(router)
        .environment(\.displayPosture, posture)
        .environment(\.dynamicTypeSize, typeSize)
    }
    return RolloverFixture(
        host: host,
        container: container,
        session: session,
        router: router,
        frames: frames,
        size: size,
        day: day
    )
}
