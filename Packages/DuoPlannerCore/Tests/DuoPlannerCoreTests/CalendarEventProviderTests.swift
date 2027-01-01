import Foundation
import Testing
@testable import DuoPlannerCore

private let dayStart = Date(timeIntervalSince1970: 1_776_211_200) // 2026-04-15 00:00:00 GMT
private let dayEnd = Date(timeIntervalSince1970: 1_776_297_600)

private func event(
    _ id: String,
    startOffset: TimeInterval,
    duration: TimeInterval = 3_600,
    allDay: Bool = false
) -> CalendarEventItem {
    CalendarEventItem(
        id: id,
        title: id,
        start: dayStart.addingTimeInterval(startOffset),
        end: dayStart.addingTimeInterval(startOffset + duration),
        isAllDay: allDay
    )
}

@Test func stubAuthStatusAndRequestAccessCoverEveryCalendarAuthStatus() async {
    let cases: [(CalendarAuthStatus, CalendarAuthStatus)] = [
        (.notDetermined, .authorized),
        (.authorized, .authorized),
        (.denied, .denied),
        (.restricted, .restricted),
        (.writeOnly, .writeOnly),
    ]
    for (initial, afterRequest) in cases {
        let stub = StubCalendarEventProvider(status: initial)
        #expect(await stub.authStatus == initial)
        #expect(await stub.requestAccess() == afterRequest)
        #expect(await stub.authStatus == afterRequest)
        #expect(initial.allowsEventRead == (initial == .authorized))
    }
}

@Test func stubEventsFilterByRangeAndSortAllDayThenStart() async throws {
    let overlapping = event("timed-late", startOffset: 7_200)
    let early = event("timed-early", startOffset: 3_600)
    let allDay = event("all-day", startOffset: 0, duration: 86_400, allDay: true)
    let outside = CalendarEventItem(
        id: "outside",
        title: "outside",
        start: dayEnd,
        end: dayEnd.addingTimeInterval(3_600)
    )
    let stub = StubCalendarEventProvider(
        status: .authorized,
        events: [overlapping, outside, early, allDay]
    )
    let fetched = try await stub.events(from: dayStart, to: dayEnd)
    #expect(fetched.map(\.id) == ["all-day", "timed-early", "timed-late"])
}

@Test func displaySortedPutsAllDayFirstThenStartDate() {
    let laterAllDay = event("b-all-day", startOffset: 100, allDay: true)
    let earlierAllDay = event("a-all-day", startOffset: 0, allDay: true)
    let timed = event("timed", startOffset: 0)
    #expect(CalendarEventItem.displaySorted([timed, laterAllDay, earlierAllDay]).map(\.id) == [
        "a-all-day", "b-all-day", "timed",
    ])
}

@MainActor
@Test func spreadSessionLoadsDayGoalsAndAuthorizedEventsWithoutRequestingAccess() async throws {
    let day = try #require(PeriodKey(rawValue: "2026-04-15"))
    let repo = MemoryGoalRepository()
    let goal = Goal(title: "Day focus", periodKey: day)
    try await repo.save(goal)
    let range = try #require(day.dateInterval())
    let stub = StubCalendarEventProvider(
        status: .authorized,
        events: [
            CalendarEventItem(id: "standup", title: "Standup", start: range.start.addingTimeInterval(3_600), end: range.start.addingTimeInterval(5_400)),
        ]
    )
    let session = SpreadSession(repository: repo, calendar: stub)
    await session.load(period: day)
    #expect(session.authStatus == .authorized)
    #expect(session.goals.map(\.id) == [goal.id])
    #expect(session.events.map(\.id) == ["standup"])
    #expect(await stub.authStatus == .authorized)
}

@MainActor
@Test func uncontestedLoadSetsEventsAndAuthStatus() async throws {
    let day = try #require(PeriodKey(rawValue: "2026-04-15"))
    let range = try #require(day.dateInterval())
    let stub = StubCalendarEventProvider(
        status: .authorized,
        events: [
            CalendarEventItem(
                id: "standup",
                title: "Standup",
                start: range.start.addingTimeInterval(3_600),
                end: range.start.addingTimeInterval(5_400)
            ),
        ]
    )
    let session = SpreadSession(repository: MemoryGoalRepository(), calendar: stub)
    await session.load(period: day)
    #expect(session.authStatus == .authorized)
    #expect(session.events.map(\.id) == ["standup"])
}

@MainActor
@Test func spreadSessionKeepsGoalsUsableWhenCalendarIsUnavailable() async throws {
    let week = try #require(PeriodKey(rawValue: "2026-W16"))
    let repo = MemoryGoalRepository()
    let weekGoal = Goal(title: "Week focus", periodKey: week)
    let dayGoal = Goal(
        title: "Done day",
        periodKey: try #require(PeriodKey(rawValue: "2026-04-15")),
        parentID: weekGoal.id,
        status: .completed
    )
    try await repo.save(weekGoal)
    try await repo.save(dayGoal)

    for status in [CalendarAuthStatus.notDetermined, .denied, .restricted, .writeOnly] {
        let stub = StubCalendarEventProvider(
            status: status,
            events: [CalendarEventItem(id: "hidden", title: "Hidden", start: Date(), end: Date().addingTimeInterval(60))]
        )
        let session = SpreadSession(repository: repo, calendar: stub)
        await session.load(period: week)
        #expect(session.authStatus == status)
        #expect(session.events.isEmpty)
        #expect(session.goals.map(\.id) == [weekGoal.id])
        #expect(session.progressByGoal[weekGoal.id] == 1)
        #expect(await stub.authStatus == status)
    }
}

@MainActor
@Test func staleSpreadLoadDoesNotOverwriteNewerLoad() async throws {
    let dayA = try #require(PeriodKey(rawValue: "2026-04-15"))
    let dayB = try #require(PeriodKey(rawValue: "2026-04-16"))
    let repo = DelayedGoalRepository()
    try await repo.save(Goal(title: "Slow day", periodKey: dayA))
    try await repo.save(Goal(title: "Fast day", periodKey: dayB))
    await repo.setDelay(period: dayA, nanoseconds: 80_000_000)
    let session = SpreadSession(
        repository: repo,
        calendar: StubCalendarEventProvider(status: .denied)
    )

    async let slow: Void = session.load(period: dayA)
    try await Task.sleep(nanoseconds: 10_000_000)
    await session.load(period: dayB)
    await slow

    #expect(session.goals.map(\.title) == ["Fast day"])
    #expect(session.lastErrorMessage == nil)
}

@MainActor
@Test func addGoalFailurePreservesDraftTitleAndSetsLastErrorMessage() async throws {
    let day = try #require(PeriodKey(rawValue: "2026-04-15"))
    let session = SpreadSession(
        repository: FailingSaveRepository(),
        calendar: StubCalendarEventProvider(status: .denied)
    )
    session.draftTitle = "Keep me"
    await session.addGoal(period: day)
    #expect(session.draftTitle == "Keep me")
    let message = try #require(session.lastErrorMessage)
    #expect(message == SpreadSession.addGoalErrorMessage)
    #expect(session.goals.isEmpty)
}

@MainActor
@Test func setStatusWritesDoingAndFailureKeepsUpdateMessage() async throws {
    let day = try #require(PeriodKey(rawValue: "2026-04-15"))
    let repo = MemoryGoalRepository()
    let goal = Goal(title: "Day focus", periodKey: day)
    try await repo.save(goal)
    let session = SpreadSession(repository: repo, calendar: StubCalendarEventProvider(status: .denied))
    await session.load(period: day)
    await session.setStatus(goal, to: .doing, period: day)
    #expect(session.goals.first?.status == .doing)
    let failing = SpreadSession(repository: FailingSaveRepository(), calendar: StubCalendarEventProvider(status: .denied))
    await failing.setStatus(goal, to: .done, period: day)
    #expect(failing.lastErrorMessage == SpreadSession.updateGoalErrorMessage)
}

@MainActor
@Test func toggleFailureSetsUpdateGoalErrorMessage() async throws {
    let day = try #require(PeriodKey(rawValue: "2026-04-15"))
    let session = SpreadSession(
        repository: FailingSaveRepository(),
        calendar: StubCalendarEventProvider(status: .denied)
    )
    let goal = Goal(title: "Existing", periodKey: day)
    await session.toggle(goal, period: day)
    #expect(session.lastErrorMessage == SpreadSession.updateGoalErrorMessage)
}

@MainActor
@Test func loadFailureSetsFixedMessageWithoutUnderlyingErrorText() async throws {
    let session = SpreadSession(
        repository: FailingAllGoalsRepository(),
        calendar: StubCalendarEventProvider(status: .denied)
    )
    await session.load(period: try #require(PeriodKey(rawValue: "2026-04-15")))
    let message = try #require(session.lastErrorMessage)
    #expect(message == SpreadSession.loadErrorMessage)
}

private actor FailingAllGoalsRepository: GoalRepository {
    func goals(for periodKey: PeriodKey) async throws -> [Goal] { [] }
    func allGoals() async throws -> [Goal] { throw LeakyRepositoryError.leak }
    func goal(id: UUID) async throws -> Goal? { nil }
    func descendants(of id: UUID) async throws -> [Goal] { [] }
    func ancestors(of id: UUID) async throws -> [Goal] { [] }
    func save(_ goal: Goal) async throws {}
    func saveAll(_ goals: [Goal]) async throws {}
    func delete(id: UUID) async throws {}

    private enum LeakyRepositoryError: LocalizedError {
        case leak
        var errorDescription: String? { "LEAKY_SYNC_TOKEN_91" }
    }
}

@MainActor
@Test func spreadSessionConnectCalendarRequestsAccessThenLoadsEvents() async throws {
    let day = try #require(PeriodKey(rawValue: "2026-04-15"))
    let range = try #require(day.dateInterval())
    let stub = StubCalendarEventProvider(
        status: .notDetermined,
        events: [
            CalendarEventItem(id: "meet", title: "Meet", start: range.start.addingTimeInterval(60), end: range.start.addingTimeInterval(120)),
        ]
    )
    let session = SpreadSession(repository: MemoryGoalRepository(), calendar: stub)
    await session.load(period: day)
    #expect(session.authStatus == .notDetermined)
    #expect(session.events.isEmpty)
    await session.connectCalendar(period: day)
    #expect(session.authStatus == .authorized)
    #expect(session.events.map(\.id) == ["meet"])
}

private actor MemoryGoalRepository: GoalRepository {
    private var stored: [UUID: Goal] = [:]

    func goals(for periodKey: PeriodKey) async throws -> [Goal] {
        stored.values.filter { $0.periodKey == periodKey }
    }

    func allGoals() async throws -> [Goal] { Array(stored.values) }

    func goal(id: UUID) async throws -> Goal? { stored[id] }

    func descendants(of id: UUID) async throws -> [Goal] {
        GoalCascade.descendants(of: id, in: Array(stored.values))
    }

    func ancestors(of id: UUID) async throws -> [Goal] {
        GoalCascade.ancestors(of: id, in: Array(stored.values))
    }

    func save(_ goal: Goal) async throws {
        var snapshot = stored.values.filter { $0.id != goal.id }
        snapshot.append(goal)
        let prior = stored[goal.id]
        try GoalCascade.validateSave(goal, replacing: prior, in: Array(snapshot))
        stored[goal.id] = goal
    }

    func saveAll(_ goals: [Goal]) async throws {
        for goal in goals { try await save(goal) }
    }

    func delete(id: UUID) async throws {
        stored.removeValue(forKey: id)
    }
}

private actor DelayedGoalRepository: GoalRepository {
    private var stored: [UUID: Goal] = [:]
    private var delayedPeriod: PeriodKey?
    private var delayNanoseconds: UInt64 = 0

    func setDelay(period: PeriodKey, nanoseconds: UInt64) {
        delayedPeriod = period
        delayNanoseconds = nanoseconds
    }

    func goals(for periodKey: PeriodKey) async throws -> [Goal] {
        if periodKey == delayedPeriod {
            try await Task.sleep(nanoseconds: delayNanoseconds)
        }
        return stored.values.filter { $0.periodKey == periodKey }
    }

    func allGoals() async throws -> [Goal] { Array(stored.values) }
    func goal(id: UUID) async throws -> Goal? { stored[id] }
    func descendants(of id: UUID) async throws -> [Goal] { GoalCascade.descendants(of: id, in: Array(stored.values)) }
    func ancestors(of id: UUID) async throws -> [Goal] { GoalCascade.ancestors(of: id, in: Array(stored.values)) }
    func save(_ goal: Goal) async throws { stored[goal.id] = goal }
    func saveAll(_ goals: [Goal]) async throws { for goal in goals { stored[goal.id] = goal } }
    func delete(id: UUID) async throws { stored.removeValue(forKey: id) }
}

private actor FailingSaveRepository: GoalRepository {
    func goals(for periodKey: PeriodKey) async throws -> [Goal] { [] }
    func allGoals() async throws -> [Goal] { [] }
    func goal(id: UUID) async throws -> Goal? { nil }
    func descendants(of id: UUID) async throws -> [Goal] { [] }
    func ancestors(of id: UUID) async throws -> [Goal] { [] }
    func save(_ goal: Goal) async throws { throw GoalCascadeError.parentNotFound }
    func saveAll(_ goals: [Goal]) async throws { throw GoalCascadeError.parentNotFound }
    func delete(id: UUID) async throws {}
}
