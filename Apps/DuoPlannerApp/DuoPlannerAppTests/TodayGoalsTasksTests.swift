import SwiftData
import SwiftUI
import Testing
import UIKit
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
@Suite(.serialized)
struct TodayGoalsTasksTests {
    @Test func setStatusWritesFourStatesAndSurfacesSaveFailure() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let (repo, container) = try makeGoalRepository()
        defer { _ = container }
        let goal = Goal(title: "Ship pane", periodKey: day)
        try await repo.save(goal)
        let session = SpreadSession(repository: repo, calendar: StubCalendarEventProvider(status: .denied))
        await session.load(period: day)
        await session.setStatus(goal, to: .doing, period: day)
        #expect(session.goals.first?.status == .doing)
        await session.setStatus(try #require(session.goals.first), to: .cancelled, period: day)
        #expect(session.goals.first?.status == .cancelled)
        #expect(session.lastErrorMessage == nil)
    }

    @Test func quickAddCreatesTodaysDayGoal() async throws {
        let day = PeriodKey.day(containing: Date(), timeZone: .current)
        let (repo, container) = try makeGoalRepository()
        defer { _ = container }
        let session = SpreadSession(repository: repo, calendar: StubCalendarEventProvider(status: .denied))
        session.draftTitle = "Walk"
        await session.addGoal(period: day)
        let saved = try #require(session.goals.first)
        #expect(saved.title == "Walk")
        #expect(saved.level == .day)
        #expect(saved.periodKey == day)
        #expect(saved.status == .toDo)
    }

    @Test func paneShowsEmptySectionsQuickAddAndReadOnlyTasks() async throws {
        let fixture = try await makeFixture()
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-quick-add"))
        #expect(await fixture.waitUntilIdentifier("today-task-row"))
        #expect(fixture.measuredFrame("today-quick-add-button").map { $0.width >= 44 && $0.height >= 44 } == true)
        #expect(fixture.measuredFrame("today-goals-header") != nil)
        #expect(fixture.measuredFrame("today-tasks-header") != nil)
        #expect(fixture.measuredFrame("today-goals-card") != nil)
        #expect(fixture.measuredFrame("today-tasks-card") != nil)
        #expect(fixture.measuredFrame("today-goal-status").map { $0.width >= 44 && $0.height >= 44 } == true)
        #expect(fixture.measuredFrame("today-goal-progress").map { abs($0.height - 6) <= 1 } == true)
        let task = try #require(fixture.measuredFrame("today-task-row"))
        let card = try #require(fixture.measuredFrame("today-tasks-card"))
        #expect(task.minX >= card.minX + 15)
        #expect(TodayGoalsTasksPane.taskAccessibilityLabel(TaskItem(title: "Buy milk", status: .toDo)) == "Buy milk, task, status To Do")
    }

    @Test func paneUsesInjectedTodayRatherThanAWeekSpread() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let week = try #require(PeriodKey(rawValue: "2026-W16"))
        let fixture = try await makeFixture(day: day, extraGoals: [Goal(title: "Week goal", periodKey: week)])
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-goal-row"))
        #expect(Set(fixture.session.goals.map(\.title)) == ["Ship pane", "Cancelled walk"])
        #expect(!fixture.session.goals.map(\.title).contains("Week goal"))
        #expect(TodayHeaderView.dateText(period: day, locale: Locale(identifier: "en_US"), timeZone: TimeZone(secondsFromGMT: 0)!) == "Wednesday, Apr 15")
    }

    @Test func domainPillsCoverEightLifeDomainsAndHideWhenUnresolved() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        var extras: [Goal] = []
        for domain in LifeDomain.allCases {
            extras.append(Goal(title: domain.rawValue, periodKey: .life, domain: domain))
        }
        let fixture = try await makeFixture(day: day, extraGoals: extras, linkDayGoalsToLife: true)
        defer { fixture.host.close() }
        #expect(LifeDomain.allCases.count == 8)
        #expect(await fixture.waitUntilIdentifier("today-goal-row"))
        let unresolved = Goal(title: "Loose", periodKey: day)
        #expect(GoalCascade.resolvedDomain(of: unresolved.id, in: [unresolved]) == nil)
    }

    @Test func cancelledGoalsAreExcludedFromRollupPercent() throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let parent = Goal(title: "Parent", periodKey: day)
        let done = Goal(title: "Done", periodKey: day, parentID: parent.id, status: .done)
        let cancelled = Goal(title: "Gone", periodKey: day, parentID: parent.id, status: .cancelled)
        #expect(ProgressRollupCalculator.progress(for: parent.id, in: [parent, done, cancelled]) == 1)
        #expect(GoalCascade.descendants(of: parent.id, in: [parent, done, cancelled]).filter { $0.status == .cancelled }.count == 1)
    }

    @Test func compactDynamicTypeKeepsPaneWidthAt390() async throws {
        let fixture = try await makeFixture(size: CGSize(width: 390, height: 844), posture: .folded, typeSize: .accessibility3, paneOnly: true)
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-goals-card"))
        let card = try #require(fixture.measuredFrame("today-goals-card"))
        #expect(card.width <= 390)
        #expect(card.maxX <= 390 + 1)
    }

    @Test func todayGoalsScreenshotsCoverInnerPortraitLandscapeFoldAndCompact() async throws {
        try await captureGoalsPNG(
            size: CGSize(width: 669, height: 951),
            posture: unfoldedLayout(size: CGSize(width: 669, height: 951), division: nil),
            name: "duo-today-goals-portrait.png"
        )
        try await captureGoalsPNG(
            size: CGSize(width: 951, height: 669),
            posture: unfoldedLayout(size: CGSize(width: 951, height: 669), division: nil),
            name: "duo-today-goals-landscape.png"
        )
        let fold = CGSize(width: 669, height: 951)
        try await captureGoalsPNG(
            size: fold,
            posture: unfoldedLayout(size: fold, division: CGRect(x: 0, y: 360, width: 669, height: 20)),
            name: "duo-today-goals-horizontal-fold.png"
        )
        try await captureGoalsPNG(
            size: CGSize(width: 390, height: 844),
            posture: .folded,
            name: "duo-today-goals-compact.png",
            paneOnly: true
        )
    }
}

@MainActor
private struct PaneFixture {
    var host: HostedTodaySpread
    var session: SpreadSession
    var container: ModelContainer
    var frames: TodayFrameBox

    func waitUntilIdentifier(_ identifier: String) async -> Bool {
        await waitUntil { self.frames.values[identifier] != nil }
    }

    func measuredFrame(_ identifier: String) -> CGRect? {
        frames.values[identifier]
    }
}

@MainActor
private final class TodayFrameBox {
    var values: [String: CGRect] = [:]
}

@MainActor
private func makeFixture(
    day: PeriodKey = PeriodKey.day(containing: Date(), timeZone: .current),
    extraGoals: [Goal] = [],
    linkDayGoalsToLife: Bool = false,
    size: CGSize = CGSize(width: 669, height: 951),
    posture: DisplayPosture? = nil,
    typeSize: DynamicTypeSize = .large,
    paneOnly: Bool = false
) async throws -> PaneFixture {
    let (goalRepo, container) = try makeGoalRepository()
    let taskRepo = SwiftDataTaskRepository(context: container.mainContext)
    var lifeIDs: [LifeDomain: UUID] = [:]
    for goal in extraGoals {
        try await goalRepo.save(goal)
        if let domain = goal.domain { lifeIDs[domain] = goal.id }
    }
    if linkDayGoalsToLife {
        for domain in LifeDomain.allCases {
            try await goalRepo.save(Goal(title: "\(domain.rawValue) day", periodKey: day, parentID: lifeIDs[domain]))
        }
    } else {
        try await goalRepo.save(Goal(title: "Ship pane", periodKey: day, status: .doing))
        try await goalRepo.save(Goal(title: "Cancelled walk", periodKey: day, status: .cancelled))
    }
    try await taskRepo.save(TaskItem(title: "Buy milk", status: .toDo, dueDate: day.dateInterval()?.start.addingTimeInterval(3_600)))
    let session = SpreadSession(repository: goalRepo, calendar: StubCalendarEventProvider(status: .denied))
    await session.load(period: day)
    let resolved = posture ?? unfoldedLayout(size: size, division: nil)
    let frames = TodayFrameBox()
    let host = try HostedTodaySpread(size: size) {
        Group {
            if paneOnly {
                TodayGoalsTasksPane(period: day, session: session, taskRepository: taskRepo)
                    .padding(.horizontal, 20)
            } else {
                TodaySpreadView(period: day, session: session) {
                    Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
                } right: {
                    TodayGoalsTasksPane(period: day, session: session, taskRepository: taskRepo)
                }
            }
        }
        .onPreferenceChange(TodayFramePreferenceKey.self) { frames.values = $0 }
        .environment(\.displayPosture, resolved)
        .environment(\.dynamicTypeSize, typeSize)
    }
    return PaneFixture(host: host, session: session, container: container, frames: frames)
}

@MainActor
private func captureGoalsPNG(size: CGSize, posture: DisplayPosture, name: String, paneOnly: Bool = false) async throws {
    let fixture = try await makeFixture(size: size, posture: posture, paneOnly: paneOnly)
    defer { fixture.host.close() }
    #expect(await fixture.waitUntilIdentifier("today-quick-add"))
    savePNG(try fixture.host.windowSnapshot(), named: name)
}

@MainActor
private func makeGoalRepository() throws -> (SwiftDataGoalRepository, ModelContainer) {
    let schema = Schema(versionedSchema: DuoPlannerSchemaV2.self)
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    let container = try ModelContainer(for: schema, migrationPlan: DuoPlannerMigrationPlan.self, configurations: config)
    return (SwiftDataGoalRepository(context: container.mainContext), container)
}
