import Foundation
import Testing
@testable import DuoPlannerCore

private func utcCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
}

private func nyCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    return calendar
}

private func day(_ raw: String) -> PeriodKey {
    PeriodKey(rawValue: raw)!
}

private func ymd(_ year: Int, _ month: Int, _ day: Int) -> ReminderDay {
    ReminderDay(year: year, month: month, day: day)
}

private func date(
    _ year: Int, _ month: Int, _ day: Int,
    _ hour: Int = 0, _ minute: Int = 0,
    calendar: Calendar
) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

private func item(
    _ id: String,
    title: String? = nil,
    due: ReminderDue,
    completed: Bool = false,
    completion: Date? = nil,
    listID: String = "list-a"
) -> ReminderItem {
    ReminderItem(
        id: id,
        title: title ?? id,
        listID: listID,
        due: due,
        isCompleted: completed,
        completionDate: completion
    )
}

@Test func groupingPutsAllDayYesterdayInOverdue() {
    let calendar = utcCalendar()
    let groups = reminderDayGroups(
        [item("all-day-yday", due: .allDay(ymd(2026, 4, 14)))],
        day: day("2026-04-15"),
        calendar: calendar
    )
    #expect(groups.overdue.map(\.id) == ["all-day-yday"])
    #expect(groups.dueToday.isEmpty)
}

@Test func groupingPutsTimedMidnightTodayInDueToday() {
    let calendar = utcCalendar()
    let midnight = date(2026, 4, 15, 0, 0, calendar: calendar)
    let groups = reminderDayGroups(
        [item("timed-midnight", due: .timed(midnight))],
        day: day("2026-04-15"),
        calendar: calendar
    )
    #expect(groups.dueToday.map(\.id) == ["timed-midnight"])
    #expect(groups.overdue.isEmpty)
}

@Test func groupingPutsTimedYesterdayLateInOverdue() {
    let calendar = utcCalendar()
    let late = date(2026, 4, 14, 23, 59, calendar: calendar)
    let groups = reminderDayGroups(
        [item("timed-late-yday", due: .timed(late))],
        day: day("2026-04-15"),
        calendar: calendar
    )
    #expect(groups.overdue.map(\.id) == ["timed-late-yday"])
    #expect(groups.dueToday.isEmpty)
}

@Test func groupingKeepsEarlierTodayTimedItemsInDueToday() {
    let calendar = utcCalendar()
    let morning = date(2026, 4, 15, 8, 0, calendar: calendar)
    let groups = reminderDayGroups(
        [item("earlier-today", due: .timed(morning))],
        day: day("2026-04-15"),
        calendar: calendar
    )
    #expect(groups.dueToday.map(\.id) == ["earlier-today"])
    #expect(groups.overdue.isEmpty)
}

@Test func groupingUsesLocalDayBoundsOnDSTSpringForward() {
    let calendar = nyCalendar()
    let today = day("2026-03-08")
    let midnightToday = date(2026, 3, 8, 0, 0, calendar: calendar)
    let lateYesterday = date(2026, 3, 7, 23, 59, calendar: calendar)
    let groups = reminderDayGroups(
        [
            item("dst-midnight", due: .timed(midnightToday)),
            item("dst-late-yday", due: .timed(lateYesterday)),
            item("dst-all-day-yday", due: .allDay(ymd(2026, 3, 7))),
        ],
        day: today,
        calendar: calendar
    )
    #expect(groups.overdue.map(\.id) == ["dst-all-day-yday", "dst-late-yday"])
    #expect(groups.dueToday.map(\.id) == ["dst-midnight"])
}

@Test func groupingKeepsItemsCompletedTodayInTheirGroup() {
    let calendar = utcCalendar()
    let completed = date(2026, 4, 15, 9, 0, calendar: calendar)
    let groups = reminderDayGroups(
        [
            item("done-overdue", due: .allDay(ymd(2026, 4, 14)), completed: true, completion: completed),
            item("done-today", due: .allDay(ymd(2026, 4, 15)), completed: true, completion: completed),
        ],
        day: day("2026-04-15"),
        calendar: calendar
    )
    #expect(groups.overdue.map(\.id) == ["done-overdue"])
    #expect(groups.overdue.first?.isCompleted == true)
    #expect(groups.dueToday.map(\.id) == ["done-today"])
    #expect(groups.dueToday.first?.isCompleted == true)
}

@Test func groupingKeepsOnlyDatedDueCases() {
    let calendar = utcCalendar()
    let groups = reminderDayGroups(
        [
            item("all-day", due: .allDay(ymd(2026, 4, 15))),
            item("timed", due: .timed(date(2026, 4, 15, 9, 0, calendar: calendar))),
        ],
        day: day("2026-04-15"),
        calendar: calendar
    )
    #expect(groups.dueToday.map(\.id) == ["all-day", "timed"])
    #expect(groups.dueToday.allSatisfy { item in
        switch item.due {
        case .allDay, .timed: true
        }
    })
}

@Test func groupingDropsItemsCompletedYesterday() {
    let calendar = utcCalendar()
    let yesterday = date(2026, 4, 14, 18, 0, calendar: calendar)
    let groups = reminderDayGroups(
        [item("done-yday", due: .allDay(ymd(2026, 4, 14)), completed: true, completion: yesterday)],
        day: day("2026-04-15"),
        calendar: calendar
    )
    #expect(groups.overdue.isEmpty)
    #expect(groups.dueToday.isEmpty)
}

@Test func groupingOrdersAllDayThenTimedThenTitleThenID() {
    let calendar = utcCalendar()
    let morning = date(2026, 4, 15, 9, 0, calendar: calendar)
    let later = date(2026, 4, 15, 10, 0, calendar: calendar)
    let groups = reminderDayGroups(
        [
            item("timed-later", title: "Alpha", due: .timed(later)),
            item("timed-b", title: "Beta", due: .timed(morning)),
            item("timed-a", title: "Alpha", due: .timed(morning)),
            item("all-day-b", title: "Beta", due: .allDay(ymd(2026, 4, 15))),
            item("all-day-a", title: "Alpha", due: .allDay(ymd(2026, 4, 15))),
            item("tie-b", title: "Same", due: .timed(morning)),
            item("tie-a", title: "Same", due: .timed(morning)),
        ],
        day: day("2026-04-15"),
        calendar: calendar
    )
    #expect(groups.dueToday.map(\.id) == [
        "all-day-a", "all-day-b", "timed-a", "timed-b", "tie-a", "tie-b", "timed-later",
    ])
}

@Test func selectionIntersectionDropsDeletedListsAndFlagsNeedsListChoice() {
    let store = InMemoryReminderListSelectionStore(selectedIDs: ["keep", "gone"])
    let kept = reconcileReminderListSelection(
        store: store,
        available: [ReminderList(id: "keep", title: "Keep"), ReminderList(id: "other", title: "Other")]
    )
    #expect(kept.selectedIDs == ["keep"])
    #expect(kept.needsListChoice == false)
    #expect(store.selectedIDs == ["keep"])

    store.setSelectedIDs(["gone"])
    let empty = reconcileReminderListSelection(
        store: store,
        available: [ReminderList(id: "keep", title: "Keep")]
    )
    #expect(empty.selectedIDs.isEmpty)
    #expect(empty.needsListChoice)
    #expect(store.selectedIDs.isEmpty)
}

@MainActor
@Test func reminderLoadNeverRequestsAccess() async throws {
    let period = day("2026-04-15")
    let provider = FakeReminderProvider(status: .notDetermined)
    let session = SpreadSession(
        repository: EmptyReminderGoalRepository(),
        calendar: StubCalendarEventProvider(status: .denied),
        reminders: provider,
        reminderLists: InMemoryReminderListSelectionStore(selectedIDs: ["list-a"])
    )
    await session.load(period: period)
    #expect(session.reminderConnection == .notConnected)
    #expect(await provider.requestCount == 0)
    await session.connectReminders(period: period)
    #expect(await provider.requestCount == 1)
}

@MainActor
@Test func reminderToggleRollsBackWithExactMessage() async throws {
    let period = day("2026-04-15")
    let calendar = utcCalendar()
    let due = date(2026, 4, 15, 9, 0, calendar: calendar)
    let reminder = item("milk", due: .timed(due))
    let provider = FakeReminderProvider(
        status: .fullAccess,
        lists: [ReminderList(id: "list-a", title: "Personal")],
        reminders: [reminder],
        failSetCompleted: true
    )
    let session = SpreadSession(
        repository: EmptyReminderGoalRepository(),
        calendar: StubCalendarEventProvider(status: .denied),
        now: { date(2026, 4, 15, 12, 0, calendar: calendar) },
        reminders: provider,
        reminderLists: InMemoryReminderListSelectionStore(selectedIDs: ["list-a"]),
        dayCalendar: calendar
    )
    await session.load(period: period)
    #expect(session.reminderConnection == .ready)
    #expect(session.reminderGroups.dueToday.map(\.isCompleted) == [false])
    await session.toggle(id: "milk")
    #expect(session.reminderGroups.dueToday.map(\.isCompleted) == [false])
    #expect(session.lastErrorMessage == "Couldn't update your reminder.")
}

@MainActor
@Test func reminderToggleCompletesAndUncompletes() async throws {
    let period = day("2026-04-15")
    let calendar = utcCalendar()
    let due = date(2026, 4, 15, 9, 0, calendar: calendar)
    let reminder = item("milk", due: .timed(due))
    let provider = FakeReminderProvider(
        status: .fullAccess,
        lists: [ReminderList(id: "list-a", title: "Personal")],
        reminders: [reminder]
    )
    let session = SpreadSession(
        repository: EmptyReminderGoalRepository(),
        calendar: StubCalendarEventProvider(status: .denied),
        now: { date(2026, 4, 15, 12, 0, calendar: calendar) },
        reminders: provider,
        reminderLists: InMemoryReminderListSelectionStore(selectedIDs: ["list-a"]),
        dayCalendar: calendar
    )
    await session.load(period: period)
    await session.toggle(id: "milk")
    #expect(session.reminderGroups.dueToday.map(\.isCompleted) == [true])
    await session.toggle(id: "milk")
    #expect(session.reminderGroups.dueToday.map(\.isCompleted) == [false])
    #expect(session.lastErrorMessage == nil)
}

@MainActor
@Test func staleReminderLoadDoesNotOverwriteNewerLoad() async throws {
    let dayA = day("2026-04-15")
    let dayB = day("2026-04-16")
    let calendar = utcCalendar()
    let provider = FakeReminderProvider(
        status: .fullAccess,
        lists: [ReminderList(id: "list-a", title: "Personal")],
        reminders: [
            item("slow", due: .timed(date(2026, 4, 15, 9, 0, calendar: calendar))),
            item("fast", due: .timed(date(2026, 4, 16, 9, 0, calendar: calendar))),
        ]
    )
    await provider.setDelay(day: dayA, nanoseconds: 80_000_000)
    let session = SpreadSession(
        repository: EmptyReminderGoalRepository(),
        calendar: StubCalendarEventProvider(status: .denied),
        reminders: provider,
        reminderLists: InMemoryReminderListSelectionStore(selectedIDs: ["list-a"]),
        dayCalendar: calendar
    )
    async let slow: Void = session.load(period: dayA)
    try await Task.sleep(nanoseconds: 10_000_000)
    await session.load(period: dayB)
    await slow
    #expect(session.reminderGroups.dueToday.map(\.id) == ["fast"])
}

@MainActor
@Test func nonDaySpreadDoesNotLoadReminders() async throws {
    let week = try #require(PeriodKey(rawValue: "2026-W16"))
    let provider = FakeReminderProvider(
        status: .fullAccess,
        lists: [ReminderList(id: "list-a", title: "Personal")],
        reminders: [item("hidden", due: .allDay(ymd(2026, 4, 15)))]
    )
    let session = SpreadSession(
        repository: EmptyReminderGoalRepository(),
        calendar: StubCalendarEventProvider(status: .denied),
        reminders: provider,
        reminderLists: InMemoryReminderListSelectionStore(selectedIDs: ["list-a"])
    )
    await session.load(period: week)
    #expect(session.reminderGroups.overdue.isEmpty)
    #expect(session.reminderGroups.dueToday.isEmpty)
    #expect(await provider.reminderFetchCount == 0)
}

final class InMemoryReminderListSelectionStore: ReminderListSelectionStore {
    var selectedIDs: [String]

    init(selectedIDs: [String] = []) {
        self.selectedIDs = selectedIDs
    }

    func setSelectedIDs(_ selectedIDs: [String]) {
        self.selectedIDs = selectedIDs
    }
}

actor FakeReminderProvider: ReminderProvider {
    var status: ReminderAuthStatus
    var storedLists: [ReminderList]
    var storedReminders: [ReminderItem]
    var failSetCompleted: Bool
    private(set) var requestCount = 0
    private(set) var reminderFetchCount = 0
    private var delayedDay: PeriodKey?
    private var delayNanoseconds: UInt64 = 0

    init(
        status: ReminderAuthStatus = .fullAccess,
        lists: [ReminderList] = [],
        reminders: [ReminderItem] = [],
        failSetCompleted: Bool = false
    ) {
        self.status = status
        self.storedLists = lists
        self.storedReminders = reminders
        self.failSetCompleted = failSetCompleted
    }

    func setDelay(day: PeriodKey, nanoseconds: UInt64) {
        delayedDay = day
        delayNanoseconds = nanoseconds
    }

    var authStatus: ReminderAuthStatus { get async { status } }

    func requestAccess() async -> ReminderAuthStatus {
        requestCount += 1
        if status == .notDetermined { status = .fullAccess }
        return status
    }

    func reminders(listIDs: [String], on day: PeriodKey) async throws -> [ReminderItem] {
        reminderFetchCount += 1
        if day == delayedDay {
            try await Task.sleep(nanoseconds: delayNanoseconds)
        }
        let allowed = Set(listIDs)
        return storedReminders.filter { allowed.contains($0.listID) }
    }

    func setCompleted(id: String, _ completed: Bool) async throws {
        if failSetCompleted { throw FakeReminderError.failed }
        guard let index = storedReminders.firstIndex(where: { $0.id == id }) else { return }
        storedReminders[index].isCompleted = completed
        storedReminders[index].completionDate = completed ? Date() : nil
    }

    func lists() async throws -> [ReminderList] { storedLists }

    private enum FakeReminderError: Error { case failed }
}

private actor EmptyReminderGoalRepository: GoalRepository {
    func goals(for periodKey: PeriodKey) async throws -> [Goal] { [] }
    func allGoals() async throws -> [Goal] { [] }
    func goal(id: UUID) async throws -> Goal? { nil }
    func descendants(of id: UUID) async throws -> [Goal] { [] }
    func ancestors(of id: UUID) async throws -> [Goal] { [] }
    func save(_ goal: Goal) async throws {}
    func delete(id: UUID) async throws {}
}
