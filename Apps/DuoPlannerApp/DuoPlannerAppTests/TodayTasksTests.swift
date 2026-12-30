import SwiftData
import SwiftUI
import Testing
import UIKit
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
@Suite(.serialized)
struct TodayTasksTests {
    @Test func populatedPaneShowsOverdueThenDueTodayInGroupingOrder() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let calendar = utcCalendar()
        let overdue = ReminderItem(
            id: "call",
            title: "Call",
            listID: "list-a",
            due: .allDay(ReminderDay(year: 2026, month: 4, day: 14))
        )
        let later = ReminderItem(
            id: "milk",
            title: "Milk",
            listID: "list-a",
            due: .timed(calendar.date(from: DateComponents(year: 2026, month: 4, day: 15, hour: 17))!)
        )
        let earlier = ReminderItem(
            id: "bread",
            title: "Bread",
            listID: "list-a",
            due: .allDay(ReminderDay(year: 2026, month: 4, day: 15))
        )
        let fixture = try await makeTasksFixture(
            day: day,
            reminders: [later, overdue, earlier],
            calendar: calendar
        )
        defer { fixture.close() }
        #expect(await fixture.waitUntilIdentifier("today-tasks-overdue"))
        #expect(await fixture.waitUntilIdentifier("today-tasks-due-today"))
        #expect(await fixture.waitUntilIdentifier("today-reminder-row-call"))
        #expect(await fixture.waitUntilIdentifier("today-reminder-row-bread"))
        #expect(await fixture.waitUntilIdentifier("today-reminder-row-milk"))
        #expect(fixture.session.reminderGroups.overdue.map(\ReminderItem.id) == ["call"])
        #expect(fixture.session.reminderGroups.dueToday.map(\ReminderItem.id) == ["bread", "milk"])
        let overdueCard = try #require(fixture.measuredFrame("today-tasks-overdue-card"))
        let dueCard = try #require(fixture.measuredFrame("today-tasks-due-today-card"))
        #expect(overdueCard.maxY <= dueCard.minY + 1)
        #expect(fixture.measuredFrame("today-reminder-check-milk").map { $0.width >= 44 - 0.01 && $0.height >= 44 - 0.01 } == true)
    }

    @Test func connectDeniedChooseEmptyAndFailedCardsShowExactCopy() async throws {
        let connect = try await makeTasksFixture(status: .notDetermined)
        defer { connect.close() }
        #expect(await connect.waitUntilIdentifier("today-tasks-card"))
        #expect(await connect.waitUntilIdentifier("today-connect-reminders"))
        #expect(await connect.provider.requestCount == 0)

        let denied = try await makeTasksFixture(status: .denied)
        defer { denied.close() }
        #expect(await denied.waitUntilIdentifier("today-tasks-card"))
        #expect(await denied.waitUntilIdentifier("today-open-reminders-settings"))

        let choose = try await makeTasksFixture(selectedIDs: [])
        defer { choose.close() }
        #expect(await choose.waitUntilIdentifier("today-tasks-card"))
        #expect(await choose.waitUntilIdentifier("today-choose-lists"))

        let empty = try await makeTasksFixture(reminders: [])
        defer { empty.close() }
        #expect(await empty.waitUntilIdentifier("today-tasks-empty"))

        let failed = try await makeTasksFixture(failFetch: true)
        defer { failed.close() }
        #expect(await failed.waitUntilIdentifier("today-reminders-try-again"))
    }

    @Test func launchDoesNotRequestRemindersAccess() async throws {
        let fixture = try await makeTasksFixture(status: .notDetermined)
        defer { fixture.close() }
        #expect(await fixture.waitUntilIdentifier("today-connect-reminders"))
        #expect(await fixture.provider.requestCount == 0)
        await fixture.session.connectReminders(period: fixture.day)
        #expect(await fixture.provider.requestCount == 1)
    }

    @Test func checkOffIsOptimisticAndRollsBackWithToastCopy() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let calendar = utcCalendar()
        let due = calendar.date(from: DateComponents(year: 2026, month: 4, day: 15, hour: 9))!
        let fixture = try await makeTasksFixture(
            day: day,
            reminders: [ReminderItem(id: "milk", title: "Milk", listID: "list-a", due: .timed(due))],
            failSetCompleted: true,
            calendar: calendar
        )
        defer { fixture.close() }
        #expect(await fixture.waitUntilIdentifier("today-reminder-check-milk"))
        #expect(await fixture.session.toggleReminder(id: "milk") == .failed)
        #expect(fixture.session.reminderGroups.dueToday.map(\ReminderItem.isCompleted) == [false])
        #expect(fixture.session.lastErrorMessage == nil)
        #expect(await fixture.session.toggleReminder(id: "milk") == .failed)
        #expect(fixture.session.reminderGroups.dueToday.map(\ReminderItem.isCompleted) == [false])
    }

    @Test func listsAndChooseButtonsPresentThePickerSheet() async throws {
        let ready = try await makeTasksFixture(
            reminders: [ReminderItem(id: "milk", title: "Milk", listID: "list-a", due: .allDay(ReminderDay(year: 2026, month: 4, day: 15)))]
        )
        defer { ready.close() }
        #expect(await ready.waitUntilIdentifier("today-tasks-lists"))
        ready.router.present(.reminderLists)
        #expect(ready.router.presentedSheet == .reminderLists)

        let choose = try await makeTasksFixture(selectedIDs: [])
        defer { choose.close() }
        #expect(await choose.waitUntilIdentifier("today-choose-lists"))
        choose.router.present(.reminderLists)
        #expect(choose.router.presentedSheet == .reminderLists)
    }

    @Test func narrowTwoPaneAXReminderRowsStayInsideTheCard() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let calendar = utcCalendar()
        let overdue = calendar.date(from: DateComponents(year: 2026, month: 4, day: 14, hour: 17))!
        let today = calendar.date(from: DateComponents(year: 2026, month: 4, day: 15, hour: 17))!
        let fixture = try await makeTasksFixture(
            day: day,
            reminders: [
                ReminderItem(id: "call", title: "Call the clinic", listID: "list-a", due: .timed(overdue)),
                ReminderItem(id: "milk", title: "Milk", listID: "list-a", due: .timed(today)),
            ],
            calendar: calendar,
            size: CGSize(width: 200, height: 844),
            narrowTwoPane: true,
            typeSize: .accessibility5
        )
        defer { fixture.close() }
        #expect(await fixture.waitUntilIdentifier("today-tasks-overdue-card"))
        #expect(await fixture.waitUntilIdentifier("today-reminder-row-call"))
        #expect(await fixture.waitUntilIdentifier("today-reminder-row-milk"))
        let overdueCard = try #require(fixture.measuredFrame("today-tasks-overdue-card"))
        let dueCard = try #require(fixture.measuredFrame("today-tasks-due-today-card"))
        let overdueRow = try #require(fixture.measuredFrame("today-reminder-row-call"))
        let dueRow = try #require(fixture.measuredFrame("today-reminder-row-milk"))
        #expect(overdueRow.minX >= overdueCard.minX - 1 && overdueRow.maxX <= overdueCard.maxX + 1)
        #expect(dueRow.minX >= dueCard.minX - 1 && dueRow.maxX <= dueCard.maxX + 1)
    }

    @Test func narrowTwoPaneReminderTitleSitsAboveTheCheckCircle() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let calendar = utcCalendar()
        let due = calendar.date(from: DateComponents(year: 2026, month: 4, day: 15, hour: 17))!
        let fixture = try await makeTasksFixture(
            day: day,
            reminders: [ReminderItem(id: "milk", title: "Milk", listID: "list-a", due: .timed(due))],
            calendar: calendar,
            size: CGSize(width: 200, height: 844),
            narrowTwoPane: true
        )
        defer { fixture.close() }
        #expect(await fixture.waitUntilIdentifier("today-reminder-title-milk"))
        #expect(await fixture.waitUntilIdentifier("today-reminder-check-milk"))
        let title = try #require(fixture.measuredFrame("today-reminder-title-milk"))
        let check = try #require(fixture.measuredFrame("today-reminder-check-milk"))
        #expect(title.maxY <= check.minY + 1)
        #expect(check.width >= 44 - 0.01 && check.height >= 44 - 0.01)
    }

    @Test func metadataAndVoiceOverCopyMatchTheSpec() throws {
        let locale = Locale(identifier: "en_US")
        let zone = TimeZone(secondsFromGMT: 0)!
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let overdue = ReminderItem(
            id: "call",
            title: "Call",
            listID: "list-a",
            due: .allDay(ReminderDay(year: 2026, month: 4, day: 14))
        )
        let timed = ReminderItem(
            id: "milk",
            title: "Milk",
            listID: "list-a",
            due: .timed(calendar.date(from: DateComponents(year: 2026, month: 4, day: 15, hour: 17))!)
        )
        let allDay = ReminderItem(
            id: "bread",
            title: "Bread",
            listID: "list-a",
            due: .allDay(ReminderDay(year: 2026, month: 4, day: 15))
        )
        let done = ReminderItem(
            id: "eggs",
            title: "Eggs",
            listID: "list-a",
            due: .timed(calendar.date(from: DateComponents(year: 2026, month: 4, day: 15, hour: 8))!),
            isCompleted: true,
            completionDate: calendar.date(from: DateComponents(year: 2026, month: 4, day: 15, hour: 9))
        )
        let overdueDate = try #require(TodayTasksSection.metadata(overdue, overdue: true, locale: locale, timeZone: zone))
        let dueTime = try #require(TodayTasksSection.metadata(timed, overdue: false, locale: locale, timeZone: zone))
        #expect(overdueDate.text == "Tue, Apr\u{00A0}14")
        let britishOverdue = try #require(TodayTasksSection.metadata(overdue, overdue: true, locale: Locale(identifier: "en_GB"), timeZone: zone))
        #expect(britishOverdue.text.contains(", "))
        #expect(britishOverdue.text.contains("\u{00A0}"))
        #expect(overdueDate.isTime == false)
        #expect(dueTime.text == "5:00\u{202F}PM")
        #expect(dueTime.isTime)
        #expect(TodayTasksSection.metadata(allDay, overdue: false, locale: locale, timeZone: zone) == nil)
        #expect(TodayTasksSection.metadata(done, overdue: false, locale: locale, timeZone: zone)?.text == "Completed")
        #expect(TodayTasksSection.rowLabel(overdue, overdue: true, metadata: overdueDate.text) == "Call, reminder, overdue, due Tue, Apr\u{00A0}14")
        #expect(TodayTasksSection.rowLabel(timed, overdue: false, metadata: dueTime.text) == "Milk, reminder, due today, 5:00\u{202F}PM")
        #expect(TodayTasksSection.rowLabel(allDay, overdue: false, metadata: nil) == "Bread, reminder, due today")
        #expect(TodayTasksSection.rowLabel(done, overdue: false, metadata: "Completed") == "Eggs, reminder, completed")
        #expect(TodayTasksSection.rowLabel(overdue, overdue: true, metadata: nil) == "Call, reminder, overdue")
        let british = try #require(TodayTasksSection.metadata(timed, overdue: false, locale: Locale(identifier: "en_GB"), timeZone: zone))
        #expect(british.isTime)
    }
}

@MainActor
private struct TasksFixture {
    var host: HostedTodaySpread
    var session: SpreadSession
    var provider: FakeTasksReminderProvider
    var frames: TasksFrameBox
    var router: PlannerRouter
    var day: PeriodKey
    var container: ModelContainer

    func waitUntilIdentifier(_ identifier: String) async -> Bool {
        await waitUntil { self.frames.values[identifier] != nil }
    }

    func measuredFrame(_ identifier: String) -> CGRect? { frames.values[identifier] }

    func close() {
        host.close()
        HostedTestStores.retain(container)
    }
}

@MainActor
private final class TasksFrameBox {
    var values: [String: CGRect] = [:]
}

@MainActor
private func makeTasksFixture(
    day: PeriodKey = PeriodKey(rawValue: "2026-04-15")!,
    reminders: [ReminderItem] = [],
    selectedIDs: [String] = ["list-a"],
    status: ReminderAuthStatus = .fullAccess,
    failFetch: Bool = false,
    failSetCompleted: Bool = false,
    calendar: Calendar = utcCalendar(),
    size: CGSize = CGSize(width: 390, height: 844),
    narrowTwoPane: Bool = false,
    typeSize: DynamicTypeSize = .large
) async throws -> TasksFixture {
    let schema = Schema(versionedSchema: DuoPlannerSchemaV3.self)
    let container = try ModelContainer(
        for: schema,
        migrationPlan: DuoPlannerMigrationPlan.self,
        configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    )
    HostedTestStores.retain(container)
    let provider = FakeTasksReminderProvider(
        lists: [ReminderList(id: "list-a", title: "Personal")],
        reminders: reminders,
        status: status,
        failFetch: failFetch,
        failSetCompleted: failSetCompleted
    )
    let session = SpreadSession(
        repository: SwiftDataGoalRepository(context: container.mainContext),
        calendar: StubCalendarEventProvider(status: .denied),
        reminders: ReminderSource(
            provider: provider,
            lists: InMemoryAppReminderListSelectionStore(selectedIDs: selectedIDs)
        ),
        dayCalendar: calendar
    )
    await session.load(period: day)
    let frames = TasksFrameBox()
    let router = PlannerRouter(activeSpread: day)
    let host = try HostedTodaySpread(size: size) {
        TodayGoalsTasksPane(period: day, session: session)
            .environment(router)
            .environment(\.displayPosture, .folded)
            .environment(\.todayNarrowTwoPane, narrowTwoPane)
            .environment(\.dynamicTypeSize, typeSize)
            .onPreferenceChange(TodayFramePreferenceKey.self) { frames.values = $0 }
    }
    return TasksFixture(
        host: host,
        session: session,
        provider: provider,
        frames: frames,
        router: router,
        day: day,
        container: container
    )
}

private func utcCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
}

actor FakeTasksReminderProvider: ReminderProvider {
    var storedLists: [ReminderList]
    var storedReminders: [ReminderItem]
    var status: ReminderAuthStatus
    var failFetch: Bool
    var failSetCompleted: Bool
    private(set) var requestCount = 0

    init(
        lists: [ReminderList],
        reminders: [ReminderItem],
        status: ReminderAuthStatus,
        failFetch: Bool,
        failSetCompleted: Bool
    ) {
        self.storedLists = lists
        self.storedReminders = reminders
        self.status = status
        self.failFetch = failFetch
        self.failSetCompleted = failSetCompleted
    }

    var authStatus: ReminderAuthStatus { get async { status } }

    func requestAccess() async -> ReminderAuthStatus {
        requestCount += 1
        if status == .notDetermined { status = .fullAccess }
        return status
    }

    func reminders(listIDs: [String], on day: PeriodKey) async throws -> [ReminderItem] {
        if failFetch { throw FakeTasksReminderError.failed }
        let allowed = Set(listIDs)
        return storedReminders.filter { allowed.contains($0.listID) }
    }

    func setCompleted(id: String, _ completed: Bool) async throws {
        if failSetCompleted { throw FakeTasksReminderError.failed }
        guard let index = storedReminders.firstIndex(where: { $0.id == id }) else { return }
        storedReminders[index].isCompleted = completed
    }

    func lists() async throws -> [ReminderList] {
        guard status == .fullAccess else { throw FakeTasksReminderError.denied }
        return storedLists
    }

    private enum FakeTasksReminderError: Error { case failed, denied }
}
