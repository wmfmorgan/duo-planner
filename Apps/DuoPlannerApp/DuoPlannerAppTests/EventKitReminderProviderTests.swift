import EventKit
import Foundation
import Testing
import DuoPlannerCore
@testable import DuoPlannerApp

@Test func reminderAuthorizationStatusMapsToCoreStates() {
    #expect(EventKitReminderProvider.map(.notDetermined) == .notDetermined)
    #expect(EventKitReminderProvider.map(.fullAccess) == .fullAccess)
    #expect(EventKitReminderProvider.map(.writeOnly) == .denied)
    #expect(EventKitReminderProvider.map(.denied) == .denied)
    #expect(EventKitReminderProvider.map(.restricted) == .denied)
}

@Test func reminderDueMappingSkipsUndatedAndSplitsAllDayFromTimed() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    #expect(EventKitReminderProvider.due(from: nil, calendar: calendar) == nil)
    #expect(
        EventKitReminderProvider.due(
            from: DateComponents(year: 2026, month: 4, day: 15),
            calendar: calendar
        ) == .allDay(ReminderDay(year: 2026, month: 4, day: 15))
    )
    let timed = EventKitReminderProvider.due(
        from: DateComponents(year: 2026, month: 4, day: 15, hour: 9, minute: 30),
        calendar: calendar
    )
    let expected = calendar.date(from: DateComponents(year: 2026, month: 4, day: 15, hour: 9, minute: 30))
    #expect(timed == .timed(expected!))
}

@Test func reminderItemMappingUsesCalendarItemIdentifierAndSkipsUndated() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let mapped = EventKitReminderProvider.item(
        id: "ext-1",
        title: "Milk",
        listID: "list-a",
        dueComponents: DateComponents(year: 2026, month: 4, day: 15),
        isCompleted: false,
        completionDate: nil,
        calendar: calendar
    )
    #expect(mapped?.id == "ext-1")
    #expect(mapped?.due == .allDay(ReminderDay(year: 2026, month: 4, day: 15)))
    #expect(
        EventKitReminderProvider.item(
            id: "ext-2",
            title: "Undated",
            listID: "list-a",
            dueComponents: nil,
            isCompleted: false,
            completionDate: nil,
            calendar: calendar
        ) == nil
    )
}

@Test func userDefaultsReminderListSelectionStoreReadsAndWritesInjectedSuite() {
    let suite = "reminders.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    let store = UserDefaultsReminderListSelectionStore(defaults: defaults)
    #expect(store.selectedIDs.isEmpty)
    store.setSelectedIDs(["list-a", "list-b"])
    #expect(store.selectedIDs == ["list-a", "list-b"])
    #expect(defaults.stringArray(forKey: "reminders.selectedListIDs") == ["list-a", "list-b"])
    defaults.removePersistentDomain(forName: suite)
}

@MainActor
@Test func reminderLoadDoesNotRequestAccessAndConnectRemindersDoes() async throws {
    let period = try #require(PeriodKey(rawValue: "2026-04-15"))
    let suite = "reminders.session.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    let lists = UserDefaultsReminderListSelectionStore(defaults: defaults)
    lists.setSelectedIDs(["list-a"])
    let provider = FakeAppReminderProvider(status: .notDetermined)
    let session = SpreadSession(
        repository: EmptyAppReminderGoalRepository(),
        calendar: StubCalendarEventProvider(status: .denied),
        reminders: ReminderSource(provider: provider, lists: lists)
    )
    await session.load(period: period)
    #expect(session.reminderConnection == .notConnected)
    #expect(await provider.requestCount == 0)
    await session.connectReminders(period: period)
    #expect(await provider.requestCount == 1)
    #expect(session.reminderConnection == .ready)
    defaults.removePersistentDomain(forName: suite)
}

actor FakeAppReminderProvider: ReminderProvider {
    var status: ReminderAuthStatus
    private(set) var requestCount = 0

    init(status: ReminderAuthStatus) {
        self.status = status
    }

    var authStatus: ReminderAuthStatus { get async { status } }

    func requestAccess() async -> ReminderAuthStatus {
        requestCount += 1
        if status == .notDetermined { status = .fullAccess }
        return status
    }

    func reminders(listIDs: [String], on day: PeriodKey) async throws -> [ReminderItem] { [] }

    func setCompleted(id: String, _ completed: Bool) async throws {}

    func lists() async throws -> [ReminderList] {
        [ReminderList(id: "list-a", title: "Personal")]
    }
}

private actor EmptyAppReminderGoalRepository: GoalRepository {
    func goals(for periodKey: PeriodKey) async throws -> [Goal] { [] }
    func allGoals() async throws -> [Goal] { [] }
    func goal(id: UUID) async throws -> Goal? { nil }
    func descendants(of id: UUID) async throws -> [Goal] { [] }
    func ancestors(of id: UUID) async throws -> [Goal] { [] }
    func save(_ goal: Goal) async throws {}
    func saveAll(_ goals: [Goal]) async throws {}
    func delete(id: UUID) async throws {}
}
