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

@Test func groupingUsesLocalDayBoundsOnDSTFallBack() {
    let calendar = nyCalendar()
    let today = day("2026-11-01")
    let range = today.dateInterval(calendar: calendar)!
    #expect(range.duration == 25 * 3_600)
    let midnightToday = date(2026, 11, 1, 0, 0, calendar: calendar)
    let lateYesterday = date(2026, 10, 31, 23, 59, calendar: calendar)
    let repeatedHour = date(2026, 11, 1, 1, 30, calendar: calendar)
    let groups = reminderDayGroups(
        [
            item("fallback-midnight", due: .timed(midnightToday)),
            item("fallback-late-yday", due: .timed(lateYesterday)),
            item("fallback-all-day-yday", due: .allDay(ymd(2026, 10, 31))),
            item("fallback-repeated-hour", due: .timed(repeatedHour)),
        ],
        day: today,
        calendar: calendar
    )
    #expect(groups.overdue.map(\.id) == ["fallback-all-day-yday", "fallback-late-yday"])
    #expect(groups.dueToday.map(\.id) == ["fallback-midnight", "fallback-repeated-hour"])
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

@Test func overdueReminderCheckedOffTodayStaysTickedInOverdue() {
    let calendar = utcCalendar()
    let completed = date(2026, 4, 15, 11, 0, calendar: calendar)
    let groups = reminderDayGroups(
        [item("checked-overdue", due: .allDay(ymd(2026, 4, 13)), completed: true, completion: completed)],
        day: day("2026-04-15"),
        calendar: calendar
    )
    #expect(groups.overdue.map(\.id) == ["checked-overdue"])
    #expect(groups.overdue.first?.isCompleted == true)
    #expect(groups.dueToday.isEmpty)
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

@Test func emptyAvailableListsKeepSavedSelectionWithoutWriting() {
    let store = InMemoryReminderListSelectionStore(selectedIDs: ["keep"])
    let kept = reconcileReminderListSelection(store: store, available: [])
    #expect(kept.selectedIDs == ["keep"])
    #expect(kept.needsListChoice == false)
    #expect(store.selectedIDs == ["keep"])
    #expect(store.writeCount == 0)
}

@MainActor
@Test func emptyAvailableListsWithSavedSelectionMarkConnectionFailed() async throws {
    let period = day("2026-04-15")
    let store = InMemoryReminderListSelectionStore(selectedIDs: ["list-a"])
    let provider = FakeReminderProvider(status: .fullAccess, lists: [])
    let session = SpreadSession(
        repository: EmptyReminderGoalRepository(),
        calendar: StubCalendarEventProvider(status: .denied),
        reminders: ReminderSource(provider: provider, lists: store)
    )
    await session.load(period: period)
    #expect(session.reminderConnection == .failed)
    #expect(session.reminderGroups.dueToday.isEmpty)
    #expect(store.selectedIDs == ["list-a"])
    #expect(store.writeCount == 0)
}

@Test func reminderListSelectionStoreRoundTripKeepsChosenIDs() {
    let store = InMemoryReminderListSelectionStore()
    #expect(store.selectedIDs.isEmpty)
    store.setSelectedIDs(["list-a", "list-b"])
    #expect(store.selectedIDs == ["list-a", "list-b"])
    store.setSelectedIDs(["list-b"])
    #expect(store.selectedIDs == ["list-b"])
}

@MainActor
@Test func changingReminderListSelectionThenReloadShowsTheNewListsReminders() async throws {
    let period = day("2026-04-15")
    let calendar = utcCalendar()
    let due = date(2026, 4, 15, 9, 0, calendar: calendar)
    let store = InMemoryReminderListSelectionStore(selectedIDs: ["list-a"])
    let provider = FakeReminderProvider(
        status: .fullAccess,
        lists: [
            ReminderList(id: "list-a", title: "Personal"),
            ReminderList(id: "list-b", title: "Work"),
        ],
        reminders: [
            item("milk", due: .timed(due), listID: "list-a"),
            item("standup", due: .timed(due), listID: "list-b"),
        ]
    )
    let session = SpreadSession(
        repository: EmptyReminderGoalRepository(),
        calendar: StubCalendarEventProvider(status: .denied),
        reminders: ReminderSource(provider: provider, lists: store),
        dayCalendar: calendar
    )
    await session.load(period: period)
    #expect(session.reminderGroups.dueToday.map(\.id) == ["milk"])
    session.setSelectedReminderListIDs(["list-b"])
    #expect(store.selectedIDs == ["list-b"])
    await session.reloadExternal(period: period)
    #expect(session.reminderGroups.dueToday.map(\.id) == ["standup"])
    #expect(session.reminderConnection == .ready)
}

@MainActor
@Test func reminderLoadNeverRequestsAccess() async throws {
    let period = day("2026-04-15")
    let provider = FakeReminderProvider(status: .notDetermined)
    let session = SpreadSession(
        repository: EmptyReminderGoalRepository(),
        calendar: StubCalendarEventProvider(status: .denied),
        reminders: ReminderSource(
            provider: provider,
            lists: InMemoryReminderListSelectionStore(selectedIDs: ["list-a"])
        )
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
        reminders: ReminderSource(
            provider: provider,
            lists: InMemoryReminderListSelectionStore(selectedIDs: ["list-a"])
        ),
        dayCalendar: calendar
    )
    await session.load(period: period)
    #expect(session.reminderConnection == .ready)
    #expect(session.reminderGroups.dueToday.map(\.isCompleted) == [false])
    #expect(await session.toggleReminder(id: "milk") == .failed)
    #expect(session.reminderGroups.dueToday.map(\.isCompleted) == [false])
    #expect(session.lastErrorMessage == nil)
}

@MainActor
@Test func twoConsecutiveFailedReminderTogglesBothReturnFailed() async throws {
    let period = day("2026-04-15")
    let calendar = utcCalendar()
    let due = date(2026, 4, 15, 9, 0, calendar: calendar)
    let provider = FakeReminderProvider(
        status: .fullAccess,
        lists: [ReminderList(id: "list-a", title: "Personal")],
        reminders: [item("milk", due: .timed(due))],
        failSetCompleted: true
    )
    let session = SpreadSession(
        repository: EmptyReminderGoalRepository(),
        calendar: StubCalendarEventProvider(status: .denied),
        now: { date(2026, 4, 15, 12, 0, calendar: calendar) },
        reminders: ReminderSource(
            provider: provider,
            lists: InMemoryReminderListSelectionStore(selectedIDs: ["list-a"])
        ),
        dayCalendar: calendar
    )
    await session.load(period: period)
    #expect(await session.toggleReminder(id: "milk") == .failed)
    #expect(await session.toggleReminder(id: "milk") == .failed)
    #expect(session.reminderGroups.dueToday.map(\.isCompleted) == [false])
    #expect(session.lastErrorMessage == nil)
}

@MainActor
@Test func secondTapWhileReminderWriteIsInFlightReturnsIgnored() async throws {
    let period = day("2026-04-15")
    let calendar = utcCalendar()
    let due = date(2026, 4, 15, 9, 0, calendar: calendar)
    let provider = FakeReminderProvider(
        status: .fullAccess,
        lists: [ReminderList(id: "list-a", title: "Personal")],
        reminders: [item("milk", due: .timed(due))]
    )
    await provider.setSaveDelay(id: "milk", nanoseconds: 80_000_000)
    let session = SpreadSession(
        repository: EmptyReminderGoalRepository(),
        calendar: StubCalendarEventProvider(status: .denied),
        now: { date(2026, 4, 15, 12, 0, calendar: calendar) },
        reminders: ReminderSource(
            provider: provider,
            lists: InMemoryReminderListSelectionStore(selectedIDs: ["list-a"])
        ),
        dayCalendar: calendar
    )
    await session.load(period: period)
    async let first: ReminderToggleOutcome = session.toggleReminder(id: "milk")
    try await Task.sleep(nanoseconds: 10_000_000)
    #expect(await session.toggleReminder(id: "milk") == .ignored)
    #expect(await first == .written)
    #expect(session.reminderGroups.dueToday.map(\.isCompleted) == [true])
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
        reminders: ReminderSource(
            provider: provider,
            lists: InMemoryReminderListSelectionStore(selectedIDs: ["list-a"])
        ),
        dayCalendar: calendar
    )
    await session.load(period: period)
    #expect(await session.toggleReminder(id: "milk") == .written)
    #expect(session.reminderGroups.dueToday.map(\.isCompleted) == [true])
    #expect(await session.toggleReminder(id: "milk") == .written)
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
        reminders: ReminderSource(
            provider: provider,
            lists: InMemoryReminderListSelectionStore(selectedIDs: ["list-a"])
        ),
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
        reminders: ReminderSource(
            provider: provider,
            lists: InMemoryReminderListSelectionStore(selectedIDs: ["list-a"])
        )
    )
    await session.load(period: week)
    #expect(session.reminderGroups.overdue.isEmpty)
    #expect(session.reminderGroups.dueToday.isEmpty)
    #expect(await provider.reminderFetchCount == 0)
}

@MainActor
@Test func failedToggleDoesNotClobberALaterSuccessfulToggle() async throws {
    let period = day("2026-04-15")
    let calendar = utcCalendar()
    let due = date(2026, 4, 15, 9, 0, calendar: calendar)
    let provider = FakeReminderProvider(
        status: .fullAccess,
        lists: [ReminderList(id: "list-a", title: "Personal")],
        reminders: [
            item("a", due: .timed(due)),
            item("b", due: .timed(due.addingTimeInterval(60))),
        ]
    )
    await provider.setSaveDelay(id: "a", nanoseconds: 80_000_000)
    await provider.setFailIDs(["a"])
    let session = SpreadSession(
        repository: EmptyReminderGoalRepository(),
        calendar: StubCalendarEventProvider(status: .denied),
        now: { date(2026, 4, 15, 12, 0, calendar: calendar) },
        reminders: ReminderSource(
            provider: provider,
            lists: InMemoryReminderListSelectionStore(selectedIDs: ["list-a"])
        ),
        dayCalendar: calendar
    )
    await session.load(period: period)
    async let failed: ReminderToggleOutcome = session.toggleReminder(id: "a")
    try await Task.sleep(nanoseconds: 10_000_000)
    #expect(await session.toggleReminder(id: "b") == .written)
    #expect(await failed == .failed)
    let byID = Dictionary(uniqueKeysWithValues: session.reminderGroups.dueToday.map { ($0.id, $0.isCompleted) })
    #expect(byID["a"] == false)
    #expect(byID["b"] == true)
    #expect(session.lastErrorMessage == nil)
}

@MainActor
@Test func failedToggleLeavesReloadedItemsInPlace() async throws {
    let period = day("2026-04-15")
    let calendar = utcCalendar()
    let due = date(2026, 4, 15, 9, 0, calendar: calendar)
    let provider = FakeReminderProvider(
        status: .fullAccess,
        lists: [ReminderList(id: "list-a", title: "Personal")],
        reminders: [item("milk", due: .timed(due))]
    )
    await provider.setSaveDelay(id: "milk", nanoseconds: 80_000_000)
    await provider.setFailIDs(["milk"])
    let session = SpreadSession(
        repository: EmptyReminderGoalRepository(),
        calendar: StubCalendarEventProvider(status: .denied),
        now: { date(2026, 4, 15, 12, 0, calendar: calendar) },
        reminders: ReminderSource(
            provider: provider,
            lists: InMemoryReminderListSelectionStore(selectedIDs: ["list-a"])
        ),
        dayCalendar: calendar
    )
    await session.load(period: period)
    async let failed: ReminderToggleOutcome = session.toggleReminder(id: "milk")
    try await Task.sleep(nanoseconds: 10_000_000)
    await provider.replaceReminders([item("bread", due: .timed(due))])
    await session.load(period: period)
    #expect(await failed == .failed)
    #expect(session.reminderGroups.dueToday.map(\.id) == ["bread"])
    #expect(session.reminderGroups.dueToday.map(\.isCompleted) == [false])
    #expect(session.lastErrorMessage == nil)
}

@MainActor
@Test func reminderLoadFailureClearsItemsAndKeepsExistingError() async throws {
    let dayA = day("2026-04-15")
    let dayB = day("2026-04-16")
    let calendar = utcCalendar()
    let provider = FakeReminderProvider(
        status: .fullAccess,
        lists: [ReminderList(id: "list-a", title: "Personal")],
        reminders: [item("milk", due: .timed(date(2026, 4, 15, 9, 0, calendar: calendar)))]
    )
    let session = SpreadSession(
        repository: EmptyReminderGoalRepository(),
        calendar: StubCalendarEventProvider(status: .denied),
        rollover: FailingRolloverService(),
        reminders: ReminderSource(
            provider: provider,
            lists: InMemoryReminderListSelectionStore(selectedIDs: ["list-a"])
        ),
        dayCalendar: calendar
    )
    await session.load(period: dayA)
    #expect(session.reminderGroups.dueToday.map(\.id) == ["milk"])
    #expect(session.lastErrorMessage == SpreadSession.rolloverErrorMessage)
    await provider.setFailFetch(true)
    await session.load(period: dayB)
    #expect(session.reminderGroups.dueToday.isEmpty)
    #expect(session.reminderGroups.overdue.isEmpty)
    #expect(session.reminderConnection == .failed)
    #expect(session.lastErrorMessage == SpreadSession.rolloverErrorMessage)
    await provider.setFailFetch(false)
    await session.load(period: dayB)
    #expect(session.reminderConnection == .ready)
}

@MainActor
@Test func reminderLoadFailureSetsFailedConnection() async throws {
    let period = day("2026-04-15")
    let calendar = utcCalendar()
    let provider = FakeReminderProvider(
        status: .fullAccess,
        lists: [ReminderList(id: "list-a", title: "Personal")],
        reminders: [item("milk", due: .timed(date(2026, 4, 15, 9, 0, calendar: calendar)))]
    )
    let session = SpreadSession(
        repository: EmptyReminderGoalRepository(),
        calendar: StubCalendarEventProvider(status: .denied),
        reminders: ReminderSource(
            provider: provider,
            lists: InMemoryReminderListSelectionStore(selectedIDs: ["list-a"])
        ),
        dayCalendar: calendar
    )
    await session.load(period: period)
    #expect(session.reminderConnection == .ready)
    await provider.setFailFetch(true)
    await session.load(period: period)
    #expect(session.reminderConnection == .failed)
    #expect(session.reminderGroups.dueToday.isEmpty)
    #expect(session.reminderGroups.overdue.isEmpty)
    #expect(session.lastErrorMessage == SpreadSession.loadErrorMessage)
}

@MainActor
@Test func successfulReminderToggleKeepsUnrelatedError() async throws {
    let period = day("2026-04-15")
    let calendar = utcCalendar()
    let due = date(2026, 4, 15, 9, 0, calendar: calendar)
    let provider = FakeReminderProvider(
        status: .fullAccess,
        lists: [ReminderList(id: "list-a", title: "Personal")],
        reminders: [item("milk", due: .timed(due))]
    )
    let session = SpreadSession(
        repository: EmptyReminderGoalRepository(),
        calendar: StubCalendarEventProvider(status: .denied),
        rollover: FailingRolloverService(),
        now: { date(2026, 4, 15, 12, 0, calendar: calendar) },
        reminders: ReminderSource(
            provider: provider,
            lists: InMemoryReminderListSelectionStore(selectedIDs: ["list-a"])
        ),
        dayCalendar: calendar
    )
    await session.load(period: period)
    #expect(session.lastErrorMessage == SpreadSession.rolloverErrorMessage)
    #expect(await session.toggleReminder(id: "milk") == .written)
    #expect(session.reminderGroups.dueToday.map(\.isCompleted) == [true])
    #expect(session.lastErrorMessage == SpreadSession.rolloverErrorMessage)
}

@MainActor
@Test func successfulReminderToggleClearsReminderUpdateError() async throws {
    let period = day("2026-04-15")
    let calendar = utcCalendar()
    let due = date(2026, 4, 15, 9, 0, calendar: calendar)
    let provider = FakeReminderProvider(
        status: .fullAccess,
        lists: [ReminderList(id: "list-a", title: "Personal")],
        reminders: [item("milk", due: .timed(due))],
        failSetCompleted: true
    )
    let session = SpreadSession(
        repository: EmptyReminderGoalRepository(),
        calendar: StubCalendarEventProvider(status: .denied),
        now: { date(2026, 4, 15, 12, 0, calendar: calendar) },
        reminders: ReminderSource(
            provider: provider,
            lists: InMemoryReminderListSelectionStore(selectedIDs: ["list-a"])
        ),
        dayCalendar: calendar
    )
    await session.load(period: period)
    #expect(await session.toggleReminder(id: "milk") == .failed)
    #expect(session.lastErrorMessage == nil)
    await provider.setFailSetCompleted(false)
    #expect(await session.toggleReminder(id: "milk") == .written)
    #expect(session.reminderGroups.dueToday.map(\.isCompleted) == [true])
    #expect(session.lastErrorMessage == nil)
}

@MainActor
@Test func reloadExternalRefreshesRemindersWithoutReloadingGoals() async throws {
    let period = day("2026-04-15")
    let calendar = utcCalendar()
    let due = date(2026, 4, 15, 9, 0, calendar: calendar)
    let repository = CountingReminderGoalRepository()
    let provider = FakeReminderProvider(
        status: .fullAccess,
        lists: [ReminderList(id: "list-a", title: "Personal")],
        reminders: [item("milk", due: .timed(due))]
    )
    let session = SpreadSession(
        repository: repository,
        calendar: StubCalendarEventProvider(status: .denied),
        reminders: ReminderSource(
            provider: provider,
            lists: InMemoryReminderListSelectionStore(selectedIDs: ["list-a"])
        ),
        dayCalendar: calendar
    )
    await session.load(period: period)
    #expect(await repository.allGoalsCount == 1)
    #expect(session.reminderGroups.dueToday.map(\.id) == ["milk"])
    await provider.replaceReminders([item("bread", due: .timed(due))])
    await session.reloadExternal(period: period)
    #expect(await repository.allGoalsCount == 1)
    #expect(session.reminderGroups.dueToday.map(\.id) == ["bread"])
}

@MainActor
@Test func reloadExternalDuringLoadStillPopulatesGoalsRolloverAndCatalog() async throws {
    let today = day("2026-04-15")
    let checkedAt = date(2026, 4, 15, 9, 0, calendar: utcCalendar())
    let repo = GatedReminderGoalRepository()
    let goal = Goal(title: "Stay", periodKey: today, status: .doing)
    try await repo.save(goal)
    let session = SpreadSession(
        repository: repo,
        calendar: StubCalendarEventProvider(status: .denied),
        rollover: DefaultRolloverService(store: GatedReminderRolloverStore(repo: repo)),
        now: { checkedAt }
    )
    await repo.armGate()
    async let loading: Void = session.load(period: today)
    await repo.waitUntilHeld()
    await session.reloadExternal(period: today)
    await repo.release()
    await loading
    #expect(session.goals.map(\.id) == [goal.id])
    #expect(session.catalog.map(\.id) == [goal.id])
    #expect(session.lastRolloverCheckedAt == checkedAt)
}

@MainActor
@Test func applyReviewStaysConfirmedWhenReloadExternalLandsMidApply() async throws {
    let today = day("2026-04-15")
    let repo = GatedReminderGoalRepository()
    var pending = Goal(title: "Pending", periodKey: today, status: .doing)
    pending.rolloverReviewDay = today
    try await repo.save(pending)
    let rollover = GatedApplyReviewService(store: GatedReminderRolloverStore(repo: repo))
    let session = SpreadSession(
        repository: repo,
        calendar: StubCalendarEventProvider(status: .denied),
        rollover: rollover
    )
    await session.load(period: today)
    await rollover.armGate()
    async let applying: Bool = session.applyReview([pending.id: .keepToday], period: today)
    await rollover.waitUntilHeld()
    await session.reloadExternal(period: today)
    await rollover.release()
    #expect(await applying == true)
}

final class InMemoryReminderListSelectionStore: ReminderListSelectionStore {
    var selectedIDs: [String]
    private(set) var writeCount = 0

    init(selectedIDs: [String] = []) {
        self.selectedIDs = selectedIDs
    }

    func setSelectedIDs(_ selectedIDs: [String]) {
        writeCount += 1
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
    private var failIDs: Set<String> = []
    private var saveDelays: [String: UInt64] = [:]
    private var failFetch = false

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

    func setFailIDs(_ ids: Set<String>) { failIDs = ids }

    func setSaveDelay(id: String, nanoseconds: UInt64) { saveDelays[id] = nanoseconds }

    func setFailFetch(_ fail: Bool) { failFetch = fail }

    func setFailSetCompleted(_ fail: Bool) { failSetCompleted = fail }

    func replaceReminders(_ reminders: [ReminderItem]) { storedReminders = reminders }

    var authStatus: ReminderAuthStatus { get async { status } }

    func requestAccess() async -> ReminderAuthStatus {
        requestCount += 1
        if status == .notDetermined { status = .fullAccess }
        return status
    }

    func reminders(listIDs: [String], on day: PeriodKey) async throws -> [ReminderItem] {
        reminderFetchCount += 1
        if failFetch { throw FakeReminderError.failed }
        if day == delayedDay {
            try await Task.sleep(nanoseconds: delayNanoseconds)
        }
        let allowed = Set(listIDs)
        return storedReminders.filter { allowed.contains($0.listID) }
    }

    func setCompleted(id: String, _ completed: Bool) async throws {
        if let delay = saveDelays[id] {
            try await Task.sleep(nanoseconds: delay)
        }
        if failSetCompleted || failIDs.contains(id) { throw FakeReminderError.failed }
        guard let index = storedReminders.firstIndex(where: { $0.id == id }) else { return }
        storedReminders[index].isCompleted = completed
        storedReminders[index].completionDate = completed ? Date() : nil
    }

    func lists() async throws -> [ReminderList] { storedLists }

    private enum FakeReminderError: Error { case failed }
}

private struct FailingRolloverService: RolloverService {
    func runRollover(today: PeriodKey) async throws -> [Goal] { throw FakeRolloverError.failed }
    func apply(_ choice: RolloverChoice, to goalID: UUID, today: PeriodKey) async throws {}
    func applyReview(_ choices: [UUID: RolloverChoice], today: PeriodKey) async throws {}

    private enum FakeRolloverError: Error { case failed }
}

private actor EmptyReminderGoalRepository: GoalRepository {
    func goals(for periodKey: PeriodKey) async throws -> [Goal] { [] }
    func allGoals() async throws -> [Goal] { [] }
    func goal(id: UUID) async throws -> Goal? { nil }
    func descendants(of id: UUID) async throws -> [Goal] { [] }
    func ancestors(of id: UUID) async throws -> [Goal] { [] }
    func save(_ goal: Goal) async throws {}
    func saveAll(_ goals: [Goal]) async throws {}
    func delete(id: UUID) async throws {}
}

private actor GatedReminderGoalRepository: GoalRepository {
    private var goals: [Goal] = []
    private var hold = false
    private var held: CheckedContinuation<Void, Never>?
    private var waitingForHold: CheckedContinuation<Void, Never>?

    func armGate() { hold = true }

    func waitUntilHeld() async {
        if held != nil { return }
        await withCheckedContinuation { waitingForHold = $0 }
    }

    func release() {
        hold = false
        held?.resume()
        held = nil
    }

    func goals(for periodKey: PeriodKey) async throws -> [Goal] {
        goals.filter { $0.periodKey == periodKey }
    }

    func snapshot() -> [Goal] { goals }

    func allGoals() async throws -> [Goal] {
        if hold {
            await withCheckedContinuation { continuation in
                held = continuation
                waitingForHold?.resume()
                waitingForHold = nil
            }
        }
        return goals
    }

    func goal(id: UUID) async throws -> Goal? { goals.first { $0.id == id } }
    func descendants(of id: UUID) async throws -> [Goal] { [] }
    func ancestors(of id: UUID) async throws -> [Goal] { [] }
    func save(_ goal: Goal) async throws {
        if let index = goals.firstIndex(where: { $0.id == goal.id }) {
            goals[index] = goal
        } else {
            goals.append(goal)
        }
    }
    func saveAll(_ goals: [Goal]) async throws { for goal in goals { try await save(goal) } }
    func delete(id: UUID) async throws { goals.removeAll { $0.id == id } }
}

private actor GatedReminderRolloverStore: RolloverStore {
    let repo: GatedReminderGoalRepository
    init(repo: GatedReminderGoalRepository) { self.repo = repo }
    func rolloverCandidates(today: PeriodKey) async throws -> [Goal] {
        RolloverPlanner.candidates(in: await repo.snapshot(), today: today)
    }
    func applyPeriodMoves(_ goals: [Goal]) async throws {
        for goal in goals { try await repo.save(goal) }
    }
    func goal(id: UUID) async throws -> Goal? { try await repo.goal(id: id) }
    func allGoals() async throws -> [Goal] { await repo.snapshot() }
}

private actor GatedApplyReviewService: RolloverService {
    private let inner: DefaultRolloverService
    private var hold = false
    private var held: CheckedContinuation<Void, Never>?
    private var waitingForHold: CheckedContinuation<Void, Never>?

    init(store: GatedReminderRolloverStore) {
        inner = DefaultRolloverService(store: store)
    }

    func armGate() { hold = true }

    func waitUntilHeld() async {
        if held != nil { return }
        await withCheckedContinuation { waitingForHold = $0 }
    }

    func release() {
        hold = false
        held?.resume()
        held = nil
    }

    func runRollover(today: PeriodKey) async throws -> [Goal] {
        try await inner.runRollover(today: today)
    }

    func apply(_ choice: RolloverChoice, to goalID: UUID, today: PeriodKey) async throws {
        try await inner.apply(choice, to: goalID, today: today)
    }

    func applyReview(_ choices: [UUID: RolloverChoice], today: PeriodKey) async throws {
        if hold {
            await withCheckedContinuation { continuation in
                held = continuation
                waitingForHold?.resume()
                waitingForHold = nil
            }
        }
        try await inner.applyReview(choices, today: today)
    }
}

private actor CountingReminderGoalRepository: GoalRepository {
    private(set) var allGoalsCount = 0
    func goals(for periodKey: PeriodKey) async throws -> [Goal] { [] }
    func allGoals() async throws -> [Goal] {
        allGoalsCount += 1
        return []
    }
    func goal(id: UUID) async throws -> Goal? { nil }
    func descendants(of id: UUID) async throws -> [Goal] { [] }
    func ancestors(of id: UUID) async throws -> [Goal] { [] }
    func save(_ goal: Goal) async throws {}
    func saveAll(_ goals: [Goal]) async throws {}
    func delete(id: UUID) async throws {}
}
