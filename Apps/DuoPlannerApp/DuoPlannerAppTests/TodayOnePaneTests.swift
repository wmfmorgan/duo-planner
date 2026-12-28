import SwiftData
import SwiftUI
import Testing
import UIKit
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
@Suite(.serialized)
struct TodayOnePaneTests {
    @Test func foldedTodayOpensOnGoalsAndTasksWithHeaderAndSwitcher() async throws {
        let fixture = try await makeOnePaneFixture()
        defer { fixture.host.close() }
        #expect(fixture.router.todaySegment == .goalsAndTasks)
        #expect(await fixture.waitUntilIdentifier("today-segment-picker"))
        #expect(await fixture.waitUntilIdentifier("today-quick-add"))
        #expect(fixture.measuredFrame("today-calendar-timeline") == nil)
        #expect(fixture.measuredFrame("today-connect-calendar") == nil)
        let picker = try #require(fixture.measuredFrame("today-segment-picker"))
        #expect(picker.minX >= 19)
        #expect(picker.maxX <= fixture.size.width - 19)
    }

    @Test func switchingToScheduleShowsTimelineAndHidesGoals() async throws {
        let fixture = try await makeOnePaneFixture()
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-quick-add"))
        fixture.router.todaySegment = .schedule
        #expect(await fixture.waitUntilIdentifier("today-calendar-timeline"))
        #expect(await fixture.waitUntilIdentifier("today-event-standup"))
        #expect(fixture.measuredFrame("today-quick-add") == nil)
        #expect(fixture.measuredFrame("today-next-event-strip") == nil)
    }

    @Test func unauthorizedScheduleShowsAccessCardNotTheStrip() async throws {
        let fixture = try await makeOnePaneFixture(status: .denied, events: [])
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-quick-add"))
        #expect(fixture.measuredFrame("today-next-event-strip") == nil)
        fixture.router.todaySegment = .schedule
        #expect(await fixture.waitUntilIdentifier("today-open-settings"))
        #expect(fixture.measuredFrame("today-calendar-timeline") == nil)
    }

    @Test func chosenSegmentPersistsAcrossPostureAndTabSwitches() async throws {
        let fixture = try await makeOnePaneFixture()
        defer { fixture.host.close() }
        fixture.router.todaySegment = .schedule
        #expect(await fixture.waitUntilIdentifier("today-calendar-timeline"))

        fixture.posture.current = unfoldedLayout(size: fixture.size, division: nil)
        #expect(await fixture.waitUntilIdentifier("today-quick-add"))
        #expect(await fixture.waitUntilIdentifier("today-calendar-timeline"))
        #expect(fixture.router.todaySegment == .schedule)

        fixture.posture.current = .folded
        #expect(await fixture.waitUntilIdentifier("today-segment-picker"))
        #expect(await waitUntil { fixture.measuredFrame("today-quick-add") == nil })
        #expect(await fixture.waitUntilIdentifier("today-calendar-timeline"))
        #expect(fixture.router.todaySegment == .schedule)

        let shell = try HostedShell(postureOverride: .folded)
        defer { shell.close() }
        #expect(await shell.waitForSelectedTab(.today))
        shell.router.todaySegment = .schedule
        shell.router.selectedTab = .goals
        #expect(await shell.waitForSelectedTab(.goals))
        shell.router.selectedTab = .today
        #expect(await shell.waitForSelectedTab(.today))
        #expect(shell.router.todaySegment == .schedule)
    }

    @Test func nextEventStripShowsUpcomingTimedEventAndTapOpensSchedule() async throws {
        let fixture = try await makeOnePaneFixture()
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-next-event-strip"))
        let strip = try #require(fixture.measuredFrame("today-next-event-strip"))
        #expect(strip.height >= 44 && strip.height <= 140)
        #expect(strip.minX >= 19)
        let standup = try #require(fixture.session.events.first { $0.id == "standup" })
        #expect(TodayOnePaneView<EmptyView, EmptyView>.stripAccessibilityLabel(standup, calendar: .current).contains("Standup"))
        TodayOnePaneView<EmptyView, EmptyView>.openSchedule(on: fixture.router)
        #expect(fixture.router.todaySegment == .schedule)
        #expect(await fixture.waitUntilIdentifier("today-calendar-timeline"))
        #expect(fixture.measuredFrame("today-next-event-strip") == nil)
    }

    @Test func nextEventStripHidesForAllDayPastAndUnauthorizedEvents() async throws {
        let day = localToday()
        let start = try #require(day.interval?.start)
        let allDay = CalendarEventItem(
            id: "offsite",
            title: "Offsite",
            start: start,
            end: start.addingTimeInterval(86_400),
            isAllDay: true,
            calendarName: "Home"
        )
        let past = CalendarEventItem(
            id: "early",
            title: "Early",
            start: start.addingTimeInterval(8 * 3_600),
            end: start.addingTimeInterval(9 * 3_600),
            calendarName: "Work"
        )
        let allDayOnly = try await makeOnePaneFixture(events: [allDay])
        defer { allDayOnly.host.close() }
        #expect(await allDayOnly.waitUntilIdentifier("today-quick-add"))
        #expect(allDayOnly.measuredFrame("today-next-event-strip") == nil)

        let pastOnly = try await makeOnePaneFixture(events: [past])
        defer { pastOnly.host.close() }
        #expect(await pastOnly.waitUntilIdentifier("today-quick-add"))
        #expect(pastOnly.measuredFrame("today-next-event-strip") == nil)

        let denied = try await makeOnePaneFixture(status: .denied)
        defer { denied.host.close() }
        #expect(await denied.waitUntilIdentifier("today-quick-add"))
        #expect(denied.measuredFrame("today-next-event-strip") == nil)
    }

    @Test func emptyGoalsAndTasksCardsSpanTheFoldedPane() async throws {
        let fixture = try await makeOnePaneFixture(events: [], empty: true)
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-goals-empty"))
        #expect(await fixture.waitUntilIdentifier("today-tasks-empty"))
        let goalsEmpty = try #require(fixture.measuredFrame("today-goals-empty"))
        let goalsCard = try #require(fixture.measuredFrame("today-goals-card"))
        let tasksEmpty = try #require(fixture.measuredFrame("today-tasks-empty"))
        let tasksCard = try #require(fixture.measuredFrame("today-tasks-card"))
        #expect(goalsEmpty.width >= goalsCard.width - 34)
        #expect(tasksEmpty.width >= tasksCard.width - 34)
        #expect(goalsCard.width >= fixture.size.width - 42)
    }

    @Test func accessibilityOnePaneHeaderAndSwitcherScrollWithGoals() async throws {
        let fixture = try await makeOnePaneFixture(typeSize: .accessibility3)
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-segment-picker"))
        #expect(await fixture.waitUntilIdentifier("today-quick-add"))
        #expect(await fixture.waitUntilIdentifier("today-title"))
        let title = try #require(fixture.measuredFrame("today-title"))
        let picker = try #require(fixture.measuredFrame("today-segment-picker"))
        #expect(title.minY >= 0)
        #expect(picker.minY > title.maxY)
        #expect(title.minY < 80)
        let elements = accessibilityTree(in: fixture.host.window)
        let header = try #require(elements.first { accessibilityIdentifier(of: $0) == "today-title" })
        #expect(header.accessibilityTraits.contains(.header))
        let titleIndex = try #require(elements.firstIndex { accessibilityIdentifier(of: $0) == "today-title" })
        let pickerIndex = try #require(elements.firstIndex { accessibilityIdentifier(of: $0) == "today-segment-picker" })
        #expect(titleIndex < pickerIndex)
    }

    @Test func accessibilityScheduleOpensAtTopWhileStandardScheduleOpensAtNow() async throws {
        let accessibility = try await makeOnePaneFixture(initialSegment: .schedule, typeSize: .accessibility3)
        defer { accessibility.host.close() }
        #expect(await accessibility.waitUntilIdentifier("today-calendar-timeline"))
        #expect(await accessibility.waitUntilIdentifier("today-title"))
        let title = try #require(accessibility.measuredFrame("today-title"))
        let picker = try #require(accessibility.measuredFrame("today-segment-picker"))
        #expect(title.minY < 80)
        #expect(picker.minY > title.maxY)
        #expect(picker.maxY < accessibility.size.height)

        let standard = try await makeOnePaneFixture(initialSegment: .schedule)
        defer { standard.host.close() }
        #expect(await standard.waitUntilIdentifier("today-now-line"))
        #expect(await waitUntil {
            guard let nowLine = standard.measuredFrame("today-now-line") else { return false }
            return standard.host.window.bounds.insetBy(dx: -1, dy: -1).intersects(nowLine)
        })
        #expect(await standard.waitUntilIdentifier("today-title"))
        let standardTitle = try #require(standard.measuredFrame("today-title"))
        #expect(standardTitle.minY < 80)
    }

    @Test func foldedGoalsAndTasksHidesVerticalScrollIndicator() async throws {
        let standard = try await makeOnePaneFixture()
        defer { standard.host.close() }
        #expect(await standard.waitUntilIdentifier("today-quick-add"))
        #expect(verticalScrollIndicatorsHidden(in: standard.host.window))

        let accessibility = try await makeOnePaneFixture(typeSize: .accessibility3)
        defer { accessibility.host.close() }
        #expect(await accessibility.waitUntilIdentifier("today-quick-add"))
        #expect(verticalScrollIndicatorsHidden(in: accessibility.host.window))
    }

    @Test func nextEventStripShowsDecorativeChevronWithoutChangingVoiceOver() async throws {
        let fixture = try await makeOnePaneFixture()
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-next-event-strip"))
        #expect(await fixture.waitUntilIdentifier("today-next-event-chevron"))
        let strip = try #require(fixture.measuredFrame("today-next-event-strip"))
        let chevron = try #require(fixture.measuredFrame("today-next-event-chevron"))
        #expect(chevron.maxX <= strip.maxX - 8)
        #expect(chevron.minX > strip.midX)
        #expect(abs(chevron.midY - strip.midY) <= 8)
        let standup = try #require(fixture.session.events.first { $0.id == "standup" })
        let label = TodayOnePaneView<EmptyView, EmptyView>.stripAccessibilityLabel(standup, calendar: .current)
        #expect(!label.localizedCaseInsensitiveContains("chevron"))
        let elements = accessibilityTree(in: fixture.host.window)
        let stripElement = try #require(elements.first { accessibilityIdentifier(of: $0) == "today-next-event-strip" })
        #expect(stripElement.accessibilityLabel == label)
        #expect(stripElement.accessibilityHint == "Switches to Schedule")
        #expect(elements.contains { accessibilityIdentifier(of: $0) == "today-next-event-chevron" } == false)
    }

    @Test func foldedTodayScreenshotsCoverGoalsAndSchedule() async throws {
        let goals = try await makeOnePaneFixture()
        defer { goals.host.close() }
        #expect(await goals.waitUntilIdentifier("today-next-event-strip"))
        #expect(await goals.waitUntilIdentifier("today-quick-add"))
        savePNG(try goals.host.windowSnapshot(), named: "duo-today-folded-goals.png")

        let schedule = try await makeOnePaneFixture(initialSegment: .schedule)
        defer { schedule.host.close() }
        #expect(await schedule.waitUntilIdentifier("today-calendar-timeline"))
        #expect(await schedule.waitUntilIdentifier("today-event-standup"))
        savePNG(try schedule.host.windowSnapshot(), named: "duo-today-folded-schedule.png")
    }
}

@MainActor
@Observable
private final class PostureBox {
    var current: DisplayPosture
    init(_ current: DisplayPosture) { self.current = current }
}

@MainActor
private struct OnePaneFixture {
    var host: HostedTodaySpread
    var session: SpreadSession
    var router: PlannerRouter
    var frames: OnePaneFrameBox
    var container: ModelContainer
    var posture: PostureBox
    var size: CGSize

    func waitUntilIdentifier(_ identifier: String) async -> Bool {
        await waitUntil { self.frames.values[identifier] != nil }
    }

    func measuredFrame(_ identifier: String) -> CGRect? { frames.values[identifier] }
}

@MainActor
private final class OnePaneFrameBox {
    var values: [String: CGRect] = [:]
}

private struct LocalToday {
    var key: PeriodKey
    var interval: DateInterval?
    var now: Date
}

private func localToday() -> LocalToday {
    let calendar = Calendar.current
    let key = PeriodKey.day(containing: Date(), timeZone: calendar.timeZone)
    let interval = key.dateInterval(calendar: calendar)
    let now = interval?.start.addingTimeInterval(10 * 3_600) ?? Date()
    return LocalToday(key: key, interval: interval, now: now)
}

private func localSampleEvents(day: LocalToday) -> [CalendarEventItem] {
    let start = day.interval?.start ?? Date()
    return [
        CalendarEventItem(
            id: "offsite",
            title: "Offsite",
            start: start,
            end: start.addingTimeInterval(86_400),
            isAllDay: true,
            calendarName: "Home",
            calendarColor: CalendarSRGB(red: 0.1, green: 0.5, blue: 0.3)
        ),
        CalendarEventItem(
            id: "standup",
            title: "Standup",
            start: start.addingTimeInterval(14 * 3_600),
            end: start.addingTimeInterval(15 * 3_600),
            calendarName: "Work",
            calendarColor: CalendarSRGB(red: 0.11, green: 0.31, blue: 0.85)
        ),
    ]
}

@MainActor
private func makeOnePaneFixture(
    status: CalendarAuthStatus = .authorized,
    events: [CalendarEventItem]? = nil,
    empty: Bool = false,
    initialSegment: TodaySegment = .goalsAndTasks,
    typeSize: DynamicTypeSize = .large
) async throws -> OnePaneFixture {
    let day = localToday()
    let size = CGSize(width: 390, height: 844)
    let (goalRepo, container) = try makeOnePaneGoalRepository()
    if !empty {
        try await goalRepo.save(Goal(title: "Ship pane", periodKey: day.key, status: .doing))
    }
    let resolvedEvents = events ?? localSampleEvents(day: day)
    let session = SpreadSession(
        repository: goalRepo,
        calendar: StubCalendarEventProvider(status: status, events: resolvedEvents)
    )
    await session.load(period: day.key)
    let taskRepo = SwiftDataTaskRepository(context: container.mainContext)
    let router = PlannerRouter(activeSpread: day.key, todaySegment: initialSegment)
    let frames = OnePaneFrameBox()
    let posture = PostureBox(.folded)
    let host = try HostedTodaySpread(size: size) {
        OnePaneHostRoot(
            period: day.key,
            router: router,
            session: session,
            taskRepository: taskRepo,
            now: day.now,
            posture: posture,
            frames: frames
        )
        .environment(\.dynamicTypeSize, typeSize)
    }
    return OnePaneFixture(
        host: host,
        session: session,
        router: router,
        frames: frames,
        container: container,
        posture: posture,
        size: size
    )
}

private struct OnePaneHostRoot: View {
    var period: PeriodKey
    @Bindable var router: PlannerRouter
    var session: SpreadSession
    var taskRepository: SwiftDataTaskRepository
    var now: Date
    @Bindable var posture: PostureBox
    var frames: OnePaneFrameBox

    var body: some View {
        TodaySpreadView(period: period, router: router, session: session, now: now) {
            TodayCalendarTimelinePane(period: period, session: session, now: now, calendar: .current)
        } right: {
            TodayGoalsTasksPane(period: period, session: session, taskRepository: taskRepository)
        }
        .environment(\.displayPosture, posture.current)
        .onPreferenceChange(TodayFramePreferenceKey.self) { frames.values = $0 }
    }
}

@MainActor
private func verticalScrollIndicatorsHidden(in root: UIView) -> Bool {
    let scrolls = scrollViews(in: root).filter { $0.bounds.height >= $0.bounds.width && $0.bounds.height > 1 }
    guard !scrolls.isEmpty else { return false }
    return scrolls.allSatisfy { !$0.showsVerticalScrollIndicator }
}

@MainActor
private func scrollViews(in view: UIView) -> [UIScrollView] {
    var found: [UIScrollView] = []
    if let scroll = view as? UIScrollView { found.append(scroll) }
    for subview in view.subviews {
        found.append(contentsOf: scrollViews(in: subview))
    }
    return found
}

@MainActor
private func makeOnePaneGoalRepository() throws -> (SwiftDataGoalRepository, ModelContainer) {
    let schema = Schema(versionedSchema: DuoPlannerSchemaV2.self)
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    let container = try ModelContainer(for: schema, migrationPlan: DuoPlannerMigrationPlan.self, configurations: config)
    return (SwiftDataGoalRepository(context: container.mainContext), container)
}
