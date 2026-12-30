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
        for status in [GoalStatus.active, .doing, .completed, .cancelled] {
            await session.setStatus(try #require(session.goals.first), to: status, period: day)
            #expect(session.goals.first?.status == status)
            #expect(session.lastErrorMessage == nil)
        }
        let failing = SpreadSession(repository: FailingGoalRepository(), calendar: StubCalendarEventProvider(status: .denied))
        await failing.setStatus(goal, to: .done, period: day)
        #expect(failing.lastErrorMessage == SpreadSession.updateGoalErrorMessage)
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
        let empty = try await makeFixture(empty: true)
        defer { empty.host.close() }
        #expect(await empty.waitUntilIdentifier("today-goals-empty"))
        #expect(await empty.waitUntilIdentifier("today-tasks-empty"))
        let goalsEmpty = try #require(empty.measuredFrame("today-goals-empty"))
        let goalsCard = try #require(empty.measuredFrame("today-goals-card"))
        let tasksEmpty = try #require(empty.measuredFrame("today-tasks-empty"))
        let tasksCard = try #require(empty.measuredFrame("today-tasks-card"))
        #expect(goalsEmpty.width >= goalsCard.width - 34)
        #expect(tasksEmpty.width >= tasksCard.width - 34)

        let fixture = try await makeFixture()
        defer { fixture.host.close() }
        let goal = try #require(fixture.session.goals.first { $0.title == "Ship pane" })
        let task = try #require(fixture.tasks.first)
        #expect(await fixture.waitUntilIdentifier("today-quick-add"))
        #expect(await fixture.waitUntilIdentifier("today-task-row-\(task.id.uuidString)"))
        #expect(fixture.measuredFrame("today-quick-add-button").map { $0.width >= 44 - 0.01 && $0.height >= 44 - 0.01 } == true)
        #expect(fixture.measuredFrame("today-goals-header") != nil)
        #expect(fixture.measuredFrame("today-tasks-header") != nil)
        #expect(fixture.measuredFrame("today-goals-card") != nil)
        #expect(fixture.measuredFrame("today-tasks-card") != nil)
        #expect(fixture.measuredFrame("today-goal-status-\(goal.id.uuidString)").map { $0.width >= 44 - 0.01 && $0.height >= 44 - 0.01 } == true)
        #expect(fixture.measuredFrame("today-goal-progress-\(goal.id.uuidString)").map { abs($0.height - 6) <= 1 } == true)
        let taskFrame = try #require(fixture.measuredFrame("today-task-row-\(task.id.uuidString)"))
        let card = try #require(fixture.measuredFrame("today-tasks-card"))
        #expect(taskFrame.minX >= card.minX + 15)
        #expect(TodayGoalsTasksPane.taskAccessibilityLabel(task) == "Buy milk, task, status To Do")
        let cancelled = try #require(fixture.session.goals.first { $0.status == .cancelled })
        #expect(fixture.measuredFrame("today-goal-progress-\(cancelled.id.uuidString)") == nil)
    }

    @Test func paneUsesInjectedTodayRatherThanAWeekSpread() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let week = try #require(PeriodKey(rawValue: "2026-W16"))
        let now = try #require(day.dateInterval()?.start.addingTimeInterval(3_600))
        let (goalRepo, container) = try makeGoalRepository()
        defer { _ = container }
        let dayGoal = Goal(title: "Ship pane", periodKey: day, status: .doing)
        try await goalRepo.save(dayGoal)
        try await goalRepo.save(Goal(title: "Week goal", periodKey: week))
        let router = PlannerRouter(activeSpread: week)
        let frames = TodayFrameBox()
        let host = try HostedTodaySpread(size: CGSize(width: 669, height: 951)) {
            RootShellView(router: router, postureOverride: .unfolded, now: now, timeZone: TimeZone(secondsFromGMT: 0)!)
                .modelContainer(container)
                .environment(\.horizontalSizeClass, .regular)
                .onPreferenceChange(TodayFramePreferenceKey.self) { frames.values = $0 }
        }
        defer { host.close() }
        #expect(router.activeSpread == week)
        #expect(await waitUntil { frames.values["today-goal-row-\(dayGoal.id.uuidString)"] != nil })
        #expect(frames.values["today-goal-row-\(dayGoal.id.uuidString)"] != nil)
        let weekGoals = try await goalRepo.goals(for: week)
        let weekID = try #require(weekGoals.first?.id)
        #expect(frames.values["today-goal-row-\(weekID.uuidString)"] == nil)
        #expect(TodayHeaderView.dateText(period: day, locale: Locale(identifier: "en_US"), timeZone: TimeZone(secondsFromGMT: 0)!) == "Wednesday, Apr 15")
    }

    @Test func domainPillsCoverEightLifeDomainsAndHideWhenUnresolved() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        var extras: [Goal] = []
        for domain in LifeDomain.allCases {
            extras.append(Goal(title: domain.rawValue, periodKey: .life, domain: domain))
        }
        let fixture = try await makeFixture(day: day, extraGoals: extras, linkDayGoalsToLife: true, seedLooseGoal: true)
        defer { fixture.host.close() }
        #expect(LifeDomain.allCases.count == 8)
        for domain in LifeDomain.allCases {
            let goal = try #require(fixture.session.goals.first { $0.title == "\(domain.rawValue) day" })
            #expect(await fixture.waitUntilIdentifier("today-goal-domain-\(goal.id.uuidString)"))
            #expect(GoalCascade.resolvedDomain(of: goal.id, in: fixture.session.catalog) == domain)
        }
        let loose = try #require(fixture.session.goals.first { $0.title == "Loose" })
        #expect(await fixture.waitUntilIdentifier("today-goal-row-\(loose.id.uuidString)"))
        #expect(fixture.measuredFrame("today-goal-domain-\(loose.id.uuidString)") == nil)
        #expect(GoalCascade.resolvedDomain(of: loose.id, in: fixture.session.catalog) == nil)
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

    @Test(arguments: [DynamicTypeSize.large, .xxxLarge, .accessibility1])
    func narrowTwoPaneGoalRowKeepsTitlePillAndPercentInsidePane(typeSize: DynamicTypeSize) async throws {
        let size = CGSize(width: 444, height: 669)
        let fixture = try await makeFixture(
            size: size,
            posture: unfoldedLayout(size: size, division: nil),
            typeSize: typeSize
        )
        defer { fixture.host.close() }
        let goal = try #require(fixture.session.goals.first { $0.title == "Ship pane" })
        #expect(await fixture.waitUntilIdentifier("today-goal-title-\(goal.id.uuidString)"))
        #expect(await fixture.waitUntilIdentifier("today-goal-domain-\(goal.id.uuidString)"))
        #expect(await fixture.waitUntilIdentifier("today-goal-percent-\(goal.id.uuidString)"))
        let layout = DisplayPosture.spreadLayout(contentBounds: CGRect(origin: .zero, size: size), division: nil)
        let pane = layout.second
        let title = try #require(fixture.measuredFrame("today-goal-title-\(goal.id.uuidString)"))
        let pill = try #require(fixture.measuredFrame("today-goal-domain-\(goal.id.uuidString)"))
        let percent = try #require(fixture.measuredFrame("today-goal-percent-\(goal.id.uuidString)"))
        let status = try #require(fixture.measuredFrame("today-goal-status-\(goal.id.uuidString)"))
        #expect(status.width >= 44 - 0.01 && status.height >= 44 - 0.01)
        let row = try #require(fixture.measuredFrame("today-goal-row-\(goal.id.uuidString)"))
        let card = try #require(fixture.measuredFrame("today-goals-card"))
        #expect(title.minX <= row.minX + 1)
        #expect(title.width >= row.width - 1)
        #expect(title.width >= card.width - 24 - 1)
        #expect(status.minY >= title.maxY - 1)
        for (name, frame) in [("title", title), ("pill", pill), ("percent", percent)] {
            #expect(frame.minX >= pane.minX - 1, "\(name) crosses the pane leading edge")
            #expect(frame.maxX <= pane.maxX + 1, "\(name) crosses the pane trailing edge")
        }
        #expect(pill.minY >= title.maxY - 1)
        #expect(pill.height <= 40)
        #expect(pill.width >= measuredWordWidth("Health", style: .caption1, weight: .semibold, typeSize: typeSize) + 16)
        #expect(percent.height <= 36)
        #expect(percent.width >= 18)
        print("narrow goal title width \(title.width) type \(typeSize)")
    }

    @Test(arguments: [DynamicTypeSize.large, .xxxLarge])
    func narrowTwoPaneNeighborhoodTitleFitsItsWord(typeSize: DynamicTypeSize) async throws {
        let size = CGSize(width: 444, height: 669)
        let fixture = try await makeFixture(
            size: size,
            posture: unfoldedLayout(size: size, division: nil),
            typeSize: typeSize,
            dayGoalTitle: "Plan a long weekend walk through the neighborhood parks with family and friends"
        )
        defer { fixture.host.close() }
        let goal = try #require(fixture.session.goals.first { $0.title.contains("neighborhood") })
        #expect(await fixture.waitUntilIdentifier("today-goal-title-\(goal.id.uuidString)"))
        let title = try #require(fixture.measuredFrame("today-goal-title-\(goal.id.uuidString)"))
        let word = measuredWordWidth("neighborhood", style: .body, weight: .medium, typeSize: typeSize)
        print("neighborhood title frame \(title.width) word \(word) type \(typeSize)")
        let row = try #require(fixture.measuredFrame("today-goal-row-\(goal.id.uuidString)"))
        #expect(title.width >= row.width - 1)
        if typeSize == .large {
            #expect(title.width >= word)
        } else {
            let layout = DisplayPosture.spreadLayout(contentBounds: CGRect(origin: .zero, size: size), division: nil)
            #expect(title.minX >= layout.second.minX - 1)
            #expect(title.maxX <= layout.second.maxX + 1)
            assertRenderedLinesWrapWholeOrHyphenated(
                "Plan a long weekend walk through the neighborhood parks with family and friends",
                width: title.width
            )
            assertWordHyphenatesWithoutBareBreak("through", narrowerThan: title.width)
            assertWordHyphenatesWithoutBareBreak("neighborhood", narrowerThan: title.width)
        }
    }

    @Test(arguments: [DynamicTypeSize.large, .xxxLarge])
    func narrowTwoPaneVoiceOverReadsTitleStatusDomainThenProgress(typeSize: DynamicTypeSize) async throws {
        let size = CGSize(width: 444, height: 669)
        let fixture = try await makeFixture(
            size: size,
            posture: unfoldedLayout(size: size, division: nil),
            typeSize: typeSize
        )
        defer { fixture.host.close() }
        let goal = try #require(fixture.session.goals.first { $0.title == "Ship pane" })
        #expect(await fixture.waitUntilIdentifier("today-goal-row-\(goal.id.uuidString)"))
        let titleID = "today-goal-title-\(goal.id.uuidString)"
        let statusID = "today-goal-status-\(goal.id.uuidString)"
        let domainID = "today-goal-domain-\(goal.id.uuidString)"
        let progressID = "today-goal-progress-\(goal.id.uuidString)"
        let percentID = "today-goal-percent-\(goal.id.uuidString)"
        let order = accessibilityIdentifiers(in: fixture.host.window).filter {
            [titleID, statusID, domainID, progressID, percentID].contains($0)
        }
        #expect(order.count >= 4)
        #expect(Array(order.prefix(3)) == [titleID, statusID, domainID])
        let tail = Array(order.dropFirst(3))
        #expect(tail.contains(progressID))
        #expect(tail.allSatisfy { $0 == progressID || $0 == percentID })
    }

    @Test func twoPaneGoalsKeepsSystemScrollIndicators() async throws {
        let fixture = try await makeFixture(
            size: CGSize(width: 951, height: 669),
            posture: unfoldedLayout(size: CGSize(width: 951, height: 669), division: nil)
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("today-quick-add"))
        let scrolls = goalsScrollViews(in: fixture.host.window)
        #expect(!scrolls.isEmpty)
        #expect(scrolls.contains { $0.showsVerticalScrollIndicator })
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
    var tasks: [TaskItem]
    var router: PlannerRouter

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
    seedLooseGoal: Bool = false,
    empty: Bool = false,
    size: CGSize = CGSize(width: 669, height: 951),
    posture: DisplayPosture? = nil,
    typeSize: DynamicTypeSize = .large,
    paneOnly: Bool = false,
    dayGoalTitle: String = "Ship pane"
) async throws -> PaneFixture {
    let (goalRepo, container) = try makeGoalRepository()
    let taskRepo = SwiftDataTaskRepository(context: container.mainContext)
    var lifeIDs: [LifeDomain: UUID] = [:]
    for goal in extraGoals {
        try await goalRepo.save(goal)
        if let domain = goal.domain { lifeIDs[domain] = goal.id }
    }
    var seededTasks: [TaskItem] = []
    if !empty {
        if linkDayGoalsToLife {
            for domain in LifeDomain.allCases {
                try await goalRepo.save(Goal(title: "\(domain.rawValue) day", periodKey: day, parentID: lifeIDs[domain]))
            }
            if seedLooseGoal {
                try await goalRepo.save(Goal(title: "Loose", periodKey: day))
            }
        } else {
            let life = Goal(title: "Thriving Health", periodKey: .life, domain: .health)
            try await goalRepo.save(life)
            try await goalRepo.save(Goal(title: dayGoalTitle, periodKey: day, parentID: life.id, status: .doing))
            try await goalRepo.save(Goal(title: "Cancelled walk", periodKey: day, status: .cancelled))
        }
        let task = TaskItem(title: "Buy milk", status: .toDo, dueDate: day.dateInterval()?.start.addingTimeInterval(3_600))
        try await taskRepo.save(task)
        seededTasks = [task]
    }
    let session = SpreadSession(repository: goalRepo, calendar: StubCalendarEventProvider(status: .denied))
    await session.load(period: day)
    let resolved = posture ?? unfoldedLayout(size: size, division: nil)
    let frames = TodayFrameBox()
    let router = PlannerRouter(activeSpread: day)
    let host = try HostedTodaySpread(size: size) {
        Group {
            if paneOnly {
                TodayGoalsTasksPane(
                    period: day,
                    session: session,
                    taskRepository: taskRepo
                )
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(TabPlaceholderView.canvas)
            } else {
                TodaySpreadView(period: day, router: router, session: session) {
                    Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
                } right: {
                    TodayGoalsTasksPane(
                        period: day,
                        session: session,
                        taskRepository: taskRepo
                    )
                }
            }
        }
        .environment(router)
        .onPreferenceChange(TodayFramePreferenceKey.self) { frames.values = $0 }
        .environment(\.displayPosture, resolved)
        .environment(\.dynamicTypeSize, typeSize)
    }
    return PaneFixture(host: host, session: session, container: container, frames: frames, tasks: seededTasks, router: router)
}

@MainActor
private func accessibilityIdentifiers(in root: NSObject) -> [String] {
    var found: [String] = []
    if let id = (root as? UIAccessibilityIdentification)?.accessibilityIdentifier, !id.isEmpty {
        found.append(id)
    }
    let count = root.accessibilityElementCount()
    if count > 0 && count != NSNotFound {
        for index in 0..<count {
            if let child = root.accessibilityElement(at: index) as? NSObject {
                found.append(contentsOf: accessibilityIdentifiers(in: child))
            }
        }
    } else if let view = root as? UIView {
        for subview in view.subviews {
            found.append(contentsOf: accessibilityIdentifiers(in: subview))
        }
    }
    return found
}

@MainActor
private func goalsScrollViews(in root: UIView) -> [UIScrollView] {
    var found: [UIScrollView] = []
    if let scroll = root as? UIScrollView, scroll.bounds.height >= scroll.bounds.width {
        found.append(scroll)
    }
    for subview in root.subviews {
        found.append(contentsOf: goalsScrollViews(in: subview))
    }
    return found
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
    let schema = Schema(versionedSchema: DuoPlannerSchemaV3.self)
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    let container = try ModelContainer(for: schema, migrationPlan: DuoPlannerMigrationPlan.self, configurations: config)
    return (SwiftDataGoalRepository(context: container.mainContext), container)
}

private func renderedTextKitLines(_ text: String, width: CGFloat) -> [String] {
    let base = UIFont.preferredFont(forTextStyle: .body, compatibleWith: UITraitCollection(preferredContentSizeCategory: .extraExtraExtraLarge))
    let font = UIFont.systemFont(ofSize: base.pointSize, weight: .medium)
    let style = NSMutableParagraphStyle()
    style.hyphenationFactor = 1
    style.lineBreakMode = .byWordWrapping
    let content = NSTextContentStorage()
    content.attributedString = NSAttributedString(string: text, attributes: [.font: font, .paragraphStyle: style])
    let layout = NSTextLayoutManager()
    content.addTextLayoutManager(layout)
    let container = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
    container.lineFragmentPadding = 0
    layout.textContainer = container
    var lines: [String] = []
    layout.enumerateTextLayoutFragments(from: content.documentRange.location, options: [.ensuresLayout]) { fragment in
        for line in fragment.textLineFragments {
            lines.append(line.attributedString.string.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return true
    }
    return lines
}

private func assertWordHyphenatesWithoutBareBreak(_ word: String, narrowerThan width: CGFloat) {
    let wordWidth = measuredWordWidth(word, style: .body, weight: .medium, typeSize: .xxxLarge)
    let layoutWidth = min(width, wordWidth - 1)
    let lines = renderedTextKitLines(word, width: layoutWidth)
    #expect(lines.count >= 2)
    #expect(lines.dropLast().allSatisfy { $0.hasSuffix("-") || $0 == word })
    #expect(!lines.contains("throug"))
    #expect(!lines.contains("h"))
}

private func assertRenderedLinesWrapWholeOrHyphenated(_ title: String, width: CGFloat) {
    let lines = renderedTextKitLines(title, width: width)
    let words = Set(title.split(separator: " ").map(String.init))
    for line in lines.dropLast() where !line.isEmpty {
        let token = line.split(separator: " ").last.map(String.init) ?? line
        let hyphenated = token.hasSuffix("-") && words.contains { $0.hasPrefix(String(token.dropLast())) && $0 != String(token.dropLast()) }
        #expect(words.contains(token) || hyphenated, "bare mid-word break in \(line)")
    }
    #expect(lines.contains { $0.contains("through") || $0.contains("throug-") || $0.contains("throu-") })
    #expect(lines.contains { $0.contains("neigh-") || $0.contains("neighborhood") })
}

private func measuredWordWidth(
    _ word: String,
    style: UIFont.TextStyle,
    weight: UIFont.Weight,
    typeSize: DynamicTypeSize
) -> CGFloat {
    let category: UIContentSizeCategory = (typeSize == .xxxLarge || typeSize.isAccessibilitySize) ? .extraExtraExtraLarge : .large
    let base = UIFont.preferredFont(forTextStyle: style, compatibleWith: UITraitCollection(preferredContentSizeCategory: category))
    let font = UIFont.systemFont(ofSize: base.pointSize, weight: weight)
    return (word as NSString).size(withAttributes: [.font: font]).width
}

private actor FailingGoalRepository: GoalRepository {
    func goals(for periodKey: PeriodKey) async throws -> [Goal] { [] }
    func allGoals() async throws -> [Goal] { [] }
    func goal(id: UUID) async throws -> Goal? { nil }
    func descendants(of id: UUID) async throws -> [Goal] { [] }
    func ancestors(of id: UUID) async throws -> [Goal] { [] }
    func save(_ goal: Goal) async throws { throw GoalCascadeError.parentNotFound }
    func delete(id: UUID) async throws {}
}
