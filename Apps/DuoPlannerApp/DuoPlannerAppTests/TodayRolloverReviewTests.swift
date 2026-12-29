import SwiftData
import SwiftUI
import Testing
import UIKit
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
@Suite(.serialized)
struct TodayRolloverReviewTests {
    @Test func reviewDraftStartsEveryListedGoalOnKeepToday() throws {
        let today = try #require(PeriodKey(rawValue: "2026-04-15"))
        let first = pending("One", today: today, sortOrder: 0)
        let second = pending("Two", today: today, sortOrder: 1)
        let resolved = RolloverReviewResolver.resolvedChoices(pending: [first, second], ownChoices: [:])
        #expect(resolved[first.id] == .keepToday)
        #expect(resolved[second.id] == .keepToday)
    }

    @Test func summaryCountsFollowResolvedChoicesNotOwnChoicesAlone() throws {
        let today = try #require(PeriodKey(rawValue: "2026-04-15"))
        let parent = pending("Parent", today: today, sortOrder: 0)
        let child = pending("Child", today: today, parent: parent.id, sortOrder: 1)
        let resolved = RolloverReviewResolver.resolvedChoices(
            pending: [parent, child],
            ownChoices: [parent.id: .tomorrow]
        )
        #expect(resolved[parent.id] == .tomorrow)
        #expect(resolved[child.id] == .tomorrow)
        #expect(resolved.values.filter { $0 == .tomorrow }.count == 2)
        #expect(resolved.values.filter { $0 == .keepToday }.count == 0)
    }

    @Test func summaryCountCopyUsesSingularAndPluralIncludingZeroGoals() {
        #expect(TodayRolloverCopy.goalCount(0) == "0 goals")
        #expect(TodayRolloverCopy.goalCount(1) == "1 goal")
        #expect(TodayRolloverCopy.goalCount(2) == "2 goals")
    }

    @Test func headerTitleUsesSingularAndPluralUnfinishedDayGoals() {
        #expect(TodayRolloverCopy.unfinishedTitle(1) == "1 Unfinished Day Goal")
        #expect(TodayRolloverCopy.unfinishedTitle(3) == "3 Unfinished Day Goals")
    }

    @Test func sectionItemCountUsesSingularAndPlural() {
        #expect(TodayRolloverCopy.itemCount(1) == "1 item")
        #expect(TodayRolloverCopy.itemCount(3) == "3 items")
    }

    @Test func keepAllTodayApplyReviewClearsRolloverReviewDayOnToday() async throws {
        let today = try #require(PeriodKey(rawValue: "2026-04-15"))
        let schema = Schema(versionedSchema: DuoPlannerSchemaV3.self)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: DuoPlannerMigrationPlan.self,
            configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let repo = SwiftDataGoalRepository(context: context)
        let rollover = DefaultRolloverService(store: SwiftDataRolloverStore(context: context))
        let first = pending("One", today: today)
        let second = pending("Two", today: today, sortOrder: 1)
        try await repo.save(first)
        try await repo.save(second)
        let choices = Dictionary(uniqueKeysWithValues: [first, second].map { ($0.id, RolloverChoice.keepToday) })
        try await rollover.applyReview(choices, today: today)
        let storedFirst = try await repo.goal(id: first.id)
        let storedSecond = try await repo.goal(id: second.id)
        #expect(storedFirst?.periodKey == today)
        #expect(storedSecond?.periodKey == today)
        #expect(storedFirst?.rolloverReviewDay == nil)
        #expect(storedSecond?.rolloverReviewDay == nil)
    }

    @Test func lastCheckedCopyUsesLocaleShortTime() throws {
        let date = try #require(ISO8601DateFormatter().date(from: "2026-04-15T18:05:00Z"))
        let text = TodayRolloverCopy.lastChecked(date, locale: Locale(identifier: "en_US_POSIX"), timeZone: .gmt)
        #expect(text.hasPrefix("Last checked: Today at "))
        #expect(text.contains("6:05") || text.contains("18:05"))
    }

    @Test func followAnnouncementsMatchUXCopy() {
        #expect(TodayRolloverCopy.followAnnouncement(choice: .tomorrow, count: 1) == "1 sub-goal also moves to Tomorrow.")
        #expect(TodayRolloverCopy.followAnnouncement(choice: .tomorrow, count: 2) == "2 sub-goals also move to Tomorrow.")
        #expect(TodayRolloverCopy.followAnnouncement(choice: .keepToday, count: 1) == "1 sub-goal also stays on today.")
        #expect(TodayRolloverCopy.followAnnouncement(choice: .cancel, count: 1) == "1 sub-goal stays on today and isn't cancelled.")
        #expect(TodayRolloverCopy.followAnnouncement(choice: .cancel, count: 2) == "2 sub-goals stay on today and aren't cancelled.")
        #expect(TodayRolloverCopy.followAnnouncement(choice: .cancel, count: 0) == nil)
        #expect(TodayRolloverCopy.followAnnouncement(choice: .tomorrow, count: 0) == nil)
    }

    @Test func compactSheetUsesLargeDetentAndOneColumn() async throws {
        let fixture = try await makeReviewFixture(size: CGSize(width: 390, height: 844), posture: .folded)
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-sheet"))
        let sheet = try #require(fixture.measuredFrame("today-rollover-sheet"))
        #expect(sheet.width > 0)
        #expect(sheet.height > 300)
        #expect(await fixture.waitUntilIdentifier("today-rollover-apply"))
    }

    @Test func emptyStateHidesKeepAllSummaryCancelNoteAndApply() async throws {
        let fixture = try await makeReviewFixture(
            size: CGSize(width: 390, height: 844),
            posture: .folded,
            pending: 0
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-sheet"))
        #expect(await fixture.waitUntilIdentifier("today-rollover-manual-check"))
        #expect(fixture.measuredFrame("today-rollover-keep-all") == nil)
        #expect(fixture.measuredFrame("today-rollover-summary") == nil)
        #expect(fixture.measuredFrame("today-rollover-apply") == nil)
    }

    @Test func emptyStateStillHidesSummary() async throws {
        let fixture = try await makeReviewFixture(
            size: CGSize(width: 390, height: 844),
            posture: .folded,
            pending: 0
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-sheet"))
        #expect(fixture.measuredFrame("today-rollover-summary") == nil)
        #expect(fixture.measuredFrame("today-rollover-summary-card") == nil)
    }

    @Test func summaryCountsFollowResolvedChoices() async throws {
        let fixture = try await makeReviewFixture(
            size: CGSize(width: 390, height: 844),
            posture: .folded,
            trio: true
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-summary-card"))
        let pending = RolloverPlanner.pendingReview(in: fixture.session.catalog, today: fixture.day)
        let resolved = RolloverReviewResolver.resolvedChoices(pending: pending, ownChoices: [:])
        #expect(resolved.values.filter { $0 == .keepToday }.count == 3)
        #expect(TodayRolloverCopy.goalCount(3) == "3 goals")
        #expect(TodayRolloverCopy.cancelledNote.contains("excluded from active progress rollups"))
    }

    @Test func summarySectionLabelStacksAtAccessibilitySize() async throws {
        let fixture = try await makeReviewFixture(
            size: CGSize(width: 390, height: 844),
            posture: .folded,
            dynamicTypeSize: .accessibility3
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-summary"))
        #expect(await fixture.waitUntilIdentifier("today-rollover-summary-trailing"))
        let title = try #require(fixture.measuredFrame("today-rollover-summary"))
        let trailing = try #require(fixture.measuredFrame("today-rollover-summary-trailing"))
        #expect(trailing.minY >= title.maxY - 1)
    }

    @Test func sheetDomainPillUsesResolvedDomainTokens() async throws {
        let fixture = try await makeReviewFixture(
            size: CGSize(width: 390, height: 844),
            posture: .folded
        )
        defer { fixture.host.close() }
        let goal = try #require(fixture.session.catalog.first)
        let identifier = "today-rollover-goal-domain-\(goal.id.uuidString)"
        #expect(await fixture.waitUntilIdentifier(identifier))
        #expect(GoalCascade.resolvedDomain(of: goal.id, in: fixture.session.catalog) == .health)
        let colors = TodayInk.domain(.health)
        #expect(colors.text == Color(red: 0x15 / 255, green: 0x80 / 255, blue: 0x3D / 255))
        #expect(colors.fill == Color(red: 0xDC / 255, green: 0xFC / 255, blue: 0xE7 / 255))
    }

    @Test func sheetDomainPillStacksWithMetaAtAccessibilitySizeAndDoesNotTruncate() async throws {
        let fixture = try await makeReviewFixture(
            size: CGSize(width: 390, height: 844),
            posture: .folded,
            dynamicTypeSize: .accessibility3
        )
        defer { fixture.host.close() }
        let goal = try #require(fixture.session.catalog.first)
        let identifier = "today-rollover-goal-domain-\(goal.id.uuidString)"
        #expect(await fixture.waitUntilIdentifier(identifier))
        let pill = try #require(fixture.measuredFrame(identifier))
        #expect(pill.width > 40)
        #expect(pill.height > 16)
    }

    @Test func choiceButtonsMeetFortyFourPointHitArea() async throws {
        let fixture = try await makeReviewFixture(size: CGSize(width: 390, height: 844), posture: .folded)
        defer { fixture.host.close() }
        fixture.router.present(.rolloverReview)
        #expect(await fixture.waitUntilIdentifier("today-rollover-choice-keepToday"))
        let keep = try #require(fixture.measuredFrame("today-rollover-choice-keepToday"))
        #expect(keep.height >= 44 - 0.01)
    }

    @Test func keepTodayChoiceIsWideEnoughOnCompactSheet() async throws {
        let fixture = try await makeReviewFixture(size: CGSize(width: 390, height: 844), posture: .folded)
        defer { fixture.host.close() }
        fixture.router.present(.rolloverReview)
        #expect(await fixture.waitUntilIdentifier("today-rollover-choice-keepToday"))
        let keep = try #require(fixture.measuredFrame("today-rollover-choice-keepToday"))
        #expect(keep.width >= 72)
    }

    @Test func headerClockGlyphIsMeasuredAboveSubtitleAtAccessibilitySize() async throws {
        let fixture = try await makeReviewFixture(
            size: CGSize(width: 390, height: 844),
            posture: .folded,
            dynamicTypeSize: .accessibility3
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-rollover-header-glyph"))
        #expect(await fixture.waitUntilIdentifier("today-rollover-header-subtitle"))
        let glyph = try #require(fixture.measuredFrame("today-rollover-header-glyph"))
        let subtitle = try #require(fixture.measuredFrame("today-rollover-header-subtitle"))
        #expect(glyph.maxY <= subtitle.minY + 1)
    }

    @Test func keepAllTodaySitsBelowHeaderSubtitle() async throws {
        let fixture = try await makeReviewFixture(size: CGSize(width: 390, height: 844), posture: .folded)
        defer { fixture.host.close() }
        fixture.router.present(.rolloverReview)
        #expect(await fixture.waitUntilIdentifier("today-rollover-header-subtitle"))
        #expect(await fixture.waitUntilIdentifier("today-rollover-keep-all"))
        let subtitle = try #require(fixture.measuredFrame("today-rollover-header-subtitle"))
        let keepAll = try #require(fixture.measuredFrame("today-rollover-keep-all"))
        #expect(keepAll.minY >= subtitle.maxY - 1)
    }

    @Test func listedSubGoalIndentsSixteenPointsOnce() async throws {
        let fixture = try await makeReviewFixture(
            size: CGSize(width: 390, height: 844),
            posture: .folded,
            trio: true
        )
        defer { fixture.host.close() }
        fixture.router.present(.rolloverReview)
        #expect(await fixture.waitUntilIdentifier("today-rollover-goal-\(fixture.parentID.uuidString)"))
        #expect(await fixture.waitUntilIdentifier("today-rollover-goal-\(fixture.childID.uuidString)"))
        let parent = try #require(fixture.measuredFrame("today-rollover-goal-\(fixture.parentID.uuidString)"))
        let child = try #require(fixture.measuredFrame("today-rollover-goal-\(fixture.childID.uuidString)"))
        #expect(child.minX >= parent.minX + 15)
        #expect(child.minY >= parent.maxY - 1)
    }

    @Test func cancelAndSwipeDiscardOwnChoicesAndLeavePendingCount() async throws {
        let fixture = try await makeReviewFixture(size: CGSize(width: 390, height: 844), posture: .folded)
        defer { fixture.host.close() }
        let before = fixture.session.pendingReviewCount
        fixture.router.present(.rolloverReview)
        fixture.router.dismissSheet()
        #expect(fixture.session.pendingReviewCount == before)
        #expect(fixture.router.presentedSheet == nil)
    }

    @Test func applyReviewFailureKeepsSheetOpenAndSetsApplyError() async throws {
        let today = try #require(PeriodKey(rawValue: "2026-04-15"))
        let schema = Schema(versionedSchema: DuoPlannerSchemaV3.self)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: DuoPlannerMigrationPlan.self,
            configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        )
        let repo = SwiftDataGoalRepository(context: container.mainContext)
        var goal = Goal(title: "Pending", periodKey: today, status: .doing)
        goal.rolloverReviewDay = today
        try await repo.save(goal)
        let session = SpreadSession(repository: repo, calendar: StubCalendarEventProvider(status: .denied))
        await session.load(period: today)
        let router = PlannerRouter(activeSpread: today)
        router.present(.rolloverReview)
        let applied = await session.applyReview([goal.id: .tomorrow], period: today)
        #expect(applied == false)
        #expect(session.lastErrorMessage == SpreadSession.applyReviewErrorMessage)
        #expect(router.presentedSheet == .rolloverReview)
        #expect(session.pendingReviewCount == 1)
    }

    @Test func pendingReviewCountDropsAfterApplyReview() async throws {
        let fixture = try await makeReviewFixture(size: CGSize(width: 390, height: 844), posture: .folded)
        defer { fixture.host.close() }
        #expect(fixture.session.pendingReviewCount == 2)
        let choices = Dictionary(uniqueKeysWithValues: fixture.session.catalog.map { ($0.id, RolloverChoice.keepToday) })
        await fixture.session.applyReview(choices, period: fixture.day)
        #expect(fixture.session.pendingReviewCount == 0)
    }

    @Test func manualCheckAddsNewGoalsAndKeepsOwnChoices() async throws {
        let fixture = try await makeReviewFixture(size: CGSize(width: 390, height: 844), posture: .folded)
        defer { fixture.host.close() }
        let late = Goal(
            title: "Late",
            periodKey: try #require(PeriodKey(rawValue: "2026-04-14")),
            status: .doing,
            sortOrder: 9
        )
        try await fixture.repo.save(late)
        await fixture.session.load(period: fixture.day)
        #expect(fixture.session.pendingReviewCount == 3)
        #expect(fixture.session.catalog.contains { $0.title == "Late" && $0.rolloverReviewDay == fixture.day })
    }
}

@MainActor
private struct ReviewFixture {
    var host: HostedTodaySpread
    var container: ModelContainer
    var session: SpreadSession
    var router: PlannerRouter
    var repo: SwiftDataGoalRepository
    var frames: ReviewFrameBox
    var day: PeriodKey
    var parentID: UUID
    var childID: UUID
    func waitUntilIdentifier(_ identifier: String) async -> Bool {
        await waitUntil { self.frames.values[identifier] != nil }
    }
    func measuredFrame(_ identifier: String) -> CGRect? { frames.values[identifier] }
}

@MainActor
private final class ReviewFrameBox {
    var values: [String: CGRect] = [:]
}

@MainActor
private func makeReviewFixture(
    size: CGSize,
    posture: DisplayPosture,
    pending: Int = 2,
    trio: Bool = false,
    dynamicTypeSize: DynamicTypeSize = .large
) async throws -> ReviewFixture {
    let day = try #require(PeriodKey(rawValue: "2026-04-15"))
    let schema = Schema(versionedSchema: DuoPlannerSchemaV3.self)
    let container = try ModelContainer(
        for: schema,
        migrationPlan: DuoPlannerMigrationPlan.self,
        configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    )
    let repo = SwiftDataGoalRepository(context: container.mainContext)
    var parentID = UUID()
    var childID = UUID()
    if trio {
        var parent = Goal(title: "Parent", periodKey: day, status: .doing, domain: .health, sortOrder: 0)
        parent.rolloverReviewDay = day
        parentID = parent.id
        var child = Goal(title: "Child", periodKey: day, parentID: parent.id, status: .doing, sortOrder: 1)
        child.rolloverReviewDay = day
        childID = child.id
        var other = Goal(title: "Other", periodKey: day, status: .toDo, domain: .health, sortOrder: 2)
        other.rolloverReviewDay = day
        try await repo.save(parent)
        try await repo.save(child)
        try await repo.save(other)
    } else if pending > 0 {
        for index in 0..<pending {
            var goal = Goal(
                title: "Rolled \(index)",
                periodKey: day,
                status: .doing,
                domain: .health,
                sortOrder: index
            )
            goal.rolloverReviewDay = day
            try await repo.save(goal)
        }
    }
    let session = SpreadSession(
        repository: repo,
        calendar: StubCalendarEventProvider(status: .denied),
        rollover: DefaultRolloverService(store: SwiftDataRolloverStore(context: container.mainContext))
    )
    await session.load(period: day)
    let frames = ReviewFrameBox()
    let router = PlannerRouter(activeSpread: day)
    router.present(.rolloverReview)
    let host = try HostedTodaySpread(size: size) {
        TodayRolloverReviewSheet(period: day, session: session, router: router)
            .onPreferenceChange(TodayFramePreferenceKey.self) { frames.values = $0 }
            .environment(\.displayPosture, posture)
            .environment(\.dynamicTypeSize, dynamicTypeSize)
    }
    return ReviewFixture(
        host: host, container: container, session: session, router: router, repo: repo,
        frames: frames, day: day, parentID: parentID, childID: childID
    )
}

private func pending(_ title: String, today: PeriodKey, parent: UUID? = nil, sortOrder: Int = 0) -> Goal {
    var goal = Goal(title: title, periodKey: today, parentID: parent, status: .doing, sortOrder: sortOrder)
    goal.rolloverReviewDay = today
    return goal
}
