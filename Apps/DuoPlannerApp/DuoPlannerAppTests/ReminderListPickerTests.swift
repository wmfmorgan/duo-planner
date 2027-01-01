import SwiftData
import SwiftUI
import Testing
import UIKit
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
@Suite(.serialized)
struct ReminderListPickerTests {
    @Test func pickerShowsListsFromFakeProvider() async throws {
        let fixture = try await makePickerFixture(
            lists: [
                ReminderList(id: "list-a", title: "Personal", color: CalendarSRGB(red: 0.1, green: 0.4, blue: 0.8)),
                ReminderList(id: "list-b", title: "Work", color: CalendarSRGB(red: 0.8, green: 0.2, blue: 0.2)),
            ]
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("reminder-lists-picker"))
        #expect(await fixture.waitUntilIdentifier("reminder-list-row-list-a"))
        #expect(await fixture.waitUntilIdentifier("reminder-list-row-list-b"))
        #expect(await fixture.waitUntilIdentifier("reminder-list-dot-list-a"))
        #expect(await fixture.waitUntilIdentifier("reminder-lists-helper"))
        #expect(await fixture.waitUntilIdentifier("reminder-lists-done"))
        #expect(await fixture.waitUntilIdentifier("reminder-lists-footer"))
        let row = try #require(fixture.measuredFrame("reminder-list-row-list-a"))
        #expect(row.height >= 44 - 0.01)
    }

    @Test func deniedStateShowsDeniedCardWithoutEmptyCopy() async throws {
        let fixture = try await makePickerFixture(
            lists: [ReminderList(id: "list-a", title: "Personal")],
            status: .denied
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("reminder-lists-open-settings"))
        #expect(await fixture.waitUntilIdentifier("reminder-lists-card"))
        #expect(fixture.measuredFrame("reminder-lists-helper") == nil)
        #expect(fixture.measuredFrame("reminder-lists-empty-title") == nil)
        #expect(fixture.measuredFrame("reminder-lists-empty-body") == nil)
        #expect(fixture.measuredFrame("reminder-list-row-list-a") == nil)
    }

    @Test func failedStateRendersTryAgainWithoutEmptyCopy() async throws {
        let fixture = try await makePickerFixture(
            provider: FakePickerReminderProvider(
                lists: [ReminderList(id: "list-a", title: "Personal")],
                failLists: true
            )
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("reminder-lists-try-again"))
        #expect(fixture.measuredFrame("reminder-lists-helper") == nil)
        #expect(fixture.measuredFrame("reminder-lists-empty-title") == nil)
        #expect(fixture.measuredFrame("reminder-list-row-list-a") == nil)
    }

    @Test func throwingProviderShowsFailedCardAndTryAgainRecovers() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let provider = FakePickerReminderProvider(
            lists: [ReminderList(id: "list-a", title: "Personal")],
            failLists: true
        )
        let session = SpreadSession(
            repository: EmptyPickerGoalRepository(),
            calendar: StubCalendarEventProvider(status: .denied),
            reminders: ReminderSource(provider: provider, lists: InMemoryAppReminderListSelectionStore())
        )
        let model = ReminderListPickerModel(session: session, period: day)
        await model.prepare()
        #expect(model.pickerState?.isFailed == true)
        await provider.setFailLists(false)
        await model.prepare()
        #expect(model.pickerState?.listIDs == ["list-a"])
    }

    @Test func togglingThenDismissingWithoutDoneLeavesStoredSelectionUnchanged() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let store = InMemoryAppReminderListSelectionStore()
        let session = SpreadSession(
            repository: EmptyPickerGoalRepository(),
            calendar: StubCalendarEventProvider(status: .denied),
            reminders: ReminderSource(
                provider: FakePickerReminderProvider(lists: [ReminderList(id: "list-a", title: "Personal")]),
                lists: store
            )
        )
        let model = ReminderListPickerModel(session: session, period: day)
        await model.prepare()
        #expect(store.selectedIDs.isEmpty)
        model.toggle("list-a")
        #expect(model.selected.contains("list-a"))
        #expect(store.selectedIDs.isEmpty)
    }

    @Test func doneSavesSelectionAndReloadsReminders() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let due = try #require(day.dateInterval()?.start.addingTimeInterval(9 * 3_600))
        let store = InMemoryAppReminderListSelectionStore()
        let session = SpreadSession(
            repository: EmptyPickerGoalRepository(),
            calendar: StubCalendarEventProvider(status: .denied),
            reminders: ReminderSource(
                provider: FakePickerReminderProvider(
                    lists: [ReminderList(id: "list-a", title: "Personal")],
                    reminders: [ReminderItem(id: "milk", title: "Milk", listID: "list-a", due: .timed(due))]
                ),
                lists: store
            )
        )
        await session.load(period: day)
        #expect(session.reminderConnection == .needsListChoice)
        let model = ReminderListPickerModel(session: session, period: day)
        await model.prepare()
        model.toggle("list-a")
        #expect(store.selectedIDs.isEmpty)
        await model.finish()
        #expect(store.selectedIDs == ["list-a"])
        #expect(session.reminderGroups.dueToday.map(\.id) == ["milk"])
        #expect(session.reminderConnection == .ready)
    }

    @Test func doneInDeniedStateLeavesStoredSelectionUnchanged() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let store = InMemoryAppReminderListSelectionStore(selectedIDs: ["list-a"])
        let session = SpreadSession(
            repository: EmptyPickerGoalRepository(),
            calendar: StubCalendarEventProvider(status: .denied),
            reminders: ReminderSource(
                provider: FakePickerReminderProvider(
                    lists: [ReminderList(id: "list-a", title: "Personal")],
                    status: .denied
                ),
                lists: store
            )
        )
        let model = ReminderListPickerModel(session: session, period: day)
        await model.prepare()
        #expect(model.pickerState?.isDenied == true)
        await model.finish()
        #expect(store.selectedIDs == ["list-a"])
    }

    @Test func emptyStateRendersWhenRemindersHasNoLists() async throws {
        let fixture = try await makePickerFixture(lists: [])
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("reminder-lists-empty-title"))
        #expect(await fixture.waitUntilIdentifier("reminder-lists-empty-body"))
        #expect(await fixture.waitUntilIdentifier("reminder-lists-empty-card"))
        #expect(fixture.measuredFrame("reminder-list-row-list-a") == nil)
    }

    @Test func staleLoadDoesNotOverwriteEventsOrAuthStatus() async throws {
        let dayA = try #require(PeriodKey(rawValue: "2026-04-15"))
        let start = try #require(dayA.dateInterval()?.start)
        let stale = CalendarEventItem(
            id: "stale",
            title: "Stale",
            start: start.addingTimeInterval(9 * 3_600),
            end: start.addingTimeInterval(10 * 3_600)
        )
        let fresh = CalendarEventItem(
            id: "fresh",
            title: "Fresh",
            start: start.addingTimeInterval(11 * 3_600),
            end: start.addingTimeInterval(12 * 3_600)
        )
        let calendar = SequencedCalendarEventProvider(
            firstStatus: .authorized,
            firstEvents: [stale],
            laterStatus: .authorized,
            laterEvents: [fresh],
            firstDelayNanoseconds: 80_000_000
        )
        let session = SpreadSession(
            repository: EmptyPickerGoalRepository(),
            calendar: calendar
        )
        async let slow: Void = session.load(period: dayA)
        try await Task.sleep(nanoseconds: 10_000_000)
        await session.reloadExternal(period: dayA)
        await slow
        #expect(session.events.map(\.id) == ["fresh"])
        #expect(session.authStatus == .authorized)
    }

    @Test func uncontestedLoadSetsEventsAndAuthStatus() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let start = try #require(day.dateInterval()?.start)
        let event = CalendarEventItem(
            id: "standup",
            title: "Standup",
            start: start.addingTimeInterval(9 * 3_600),
            end: start.addingTimeInterval(10 * 3_600)
        )
        let session = SpreadSession(
            repository: EmptyPickerGoalRepository(),
            calendar: StubCalendarEventProvider(status: .authorized, events: [event])
        )
        await session.load(period: day)
        #expect(session.events.map(\.id) == ["standup"])
        #expect(session.authStatus == .authorized)
    }

    @Test func pushedPickerHasNoDoneButton() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let session = SpreadSession(
            repository: EmptyPickerGoalRepository(),
            calendar: StubCalendarEventProvider(status: .denied),
            reminders: ReminderSource(
                provider: FakePickerReminderProvider(lists: [ReminderList(id: "list-a", title: "Personal")]),
                lists: InMemoryAppReminderListSelectionStore(selectedIDs: ["list-a"])
            )
        )
        await session.load(period: day)
        let frames = PickerFrameBox()
        let host = try HostedTodaySpread(size: CGSize(width: 390, height: 844)) {
            NavigationStack {
                ReminderListPickerView(session: session, period: day, presentation: .pushed)
            }
            .environment(\.displayPosture, .folded)
            .onPreferenceChange(TodayFramePreferenceKey.self) { frames.values = $0 }
        }
        defer { host.close() }
        #expect(await waitUntil { frames.values["reminder-list-row-list-a"] != nil })
        #expect(frames.values["reminder-lists-done"] == nil)
    }

    @Test func settingsRemindersRowShowsOnTheVisionTab() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let schema = Schema(versionedSchema: DuoPlannerSchemaV3.self)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: DuoPlannerMigrationPlan.self,
            configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        )
        HostedTestStores.retain(container)
        let router = PlannerRouter(activeSpread: day)
        let frames = PickerFrameBox()
        let host = try HostedTodaySpread(size: CGSize(width: 390, height: 844)) {
            RootShellView(
                router: router,
                providers: PlannerProviders(
                    calendar: StubCalendarEventProvider(status: .denied),
                    reminders: ReminderSource(
                        provider: FakePickerReminderProvider(lists: [ReminderList(id: "list-a", title: "Personal")]),
                        lists: InMemoryAppReminderListSelectionStore()
                    )
                )
            )
            .modelContainer(container)
            .environment(\.horizontalSizeClass, .compact)
            .onPreferenceChange(TodayFramePreferenceKey.self) { frames.values = $0 }
        }
        defer { host.close() }
        router.selectedTab = .vision
        #expect(await waitUntil { frames.values["settings-reminders"] != nil })
        #expect(frames.values["settings-reminders"] != nil)
    }
}

@MainActor
private struct PickerFixture {
    var host: HostedTodaySpread
    var session: SpreadSession
    var store: InMemoryAppReminderListSelectionStore
    var frames: PickerFrameBox

    func waitUntilIdentifier(_ identifier: String) async -> Bool {
        await waitUntil { self.frames.values[identifier] != nil }
    }

    func measuredFrame(_ identifier: String) -> CGRect? { frames.values[identifier] }
}

@MainActor
private final class PickerFrameBox {
    var values: [String: CGRect] = [:]
}

@MainActor
private func makePickerFixture(
    lists: [ReminderList] = [],
    selectedIDs: [String] = [],
    status: ReminderAuthStatus = .fullAccess,
    provider: FakePickerReminderProvider? = nil
) async throws -> PickerFixture {
    let day = try #require(PeriodKey(rawValue: "2026-04-15"))
    let store = InMemoryAppReminderListSelectionStore(selectedIDs: selectedIDs)
    let resolved = provider ?? FakePickerReminderProvider(lists: lists, status: status)
    let session = SpreadSession(
        repository: EmptyPickerGoalRepository(),
        calendar: StubCalendarEventProvider(status: .denied),
        reminders: ReminderSource(
            provider: resolved,
            lists: store
        )
    )
    await session.load(period: day)
    let frames = PickerFrameBox()
    let host = try HostedTodaySpread(size: CGSize(width: 390, height: 844)) {
        ReminderListPickerView(session: session, period: day, presentation: .sheet)
            .environment(\.displayPosture, .folded)
            .onPreferenceChange(TodayFramePreferenceKey.self) { frames.values = $0 }
    }
    return PickerFixture(host: host, session: session, store: store, frames: frames)
}

final class InMemoryAppReminderListSelectionStore: ReminderListSelectionStore {
    var selectedIDs: [String]

    init(selectedIDs: [String] = []) {
        self.selectedIDs = selectedIDs
    }

    func setSelectedIDs(_ selectedIDs: [String]) {
        self.selectedIDs = selectedIDs
    }
}

actor FakePickerReminderProvider: ReminderProvider {
    var storedLists: [ReminderList]
    var storedReminders: [ReminderItem]
    var status: ReminderAuthStatus
    var failLists: Bool

    init(
        lists: [ReminderList],
        reminders: [ReminderItem] = [],
        status: ReminderAuthStatus = .fullAccess,
        failLists: Bool = false
    ) {
        self.storedLists = lists
        self.storedReminders = reminders
        self.status = status
        self.failLists = failLists
    }

    func setFailLists(_ fail: Bool) { failLists = fail }

    var authStatus: ReminderAuthStatus { get async { status } }

    func requestAccess() async -> ReminderAuthStatus {
        if status == .notDetermined { status = .fullAccess }
        return status
    }

    func reminders(listIDs: [String], on day: PeriodKey) async throws -> [ReminderItem] {
        let allowed = Set(listIDs)
        return storedReminders.filter { allowed.contains($0.listID) }
    }

    func setCompleted(id: String, _ completed: Bool) async throws {}

    func lists() async throws -> [ReminderList] {
        if failLists { throw FakePickerReminderError.failed }
        guard status == .fullAccess else { throw FakePickerReminderError.denied }
        return storedLists
    }

    private enum FakePickerReminderError: Error {
        case failed
        case denied
    }
}

private extension PickerState {
    var isFailed: Bool {
        if case .failed = self { return true }
        return false
    }

    var isDenied: Bool {
        if case .denied = self { return true }
        return false
    }

    var listIDs: [String] {
        if case .lists(let lists) = self { return lists.map(\.id) }
        return []
    }
}

private actor EmptyPickerGoalRepository: GoalRepository {
    func goals(for periodKey: PeriodKey) async throws -> [Goal] { [] }
    func allGoals() async throws -> [Goal] { [] }
    func goal(id: UUID) async throws -> Goal? { nil }
    func descendants(of id: UUID) async throws -> [Goal] { [] }
    func ancestors(of id: UUID) async throws -> [Goal] { [] }
    func save(_ goal: Goal) async throws {}
    func saveAll(_ goals: [Goal]) async throws {}
    func delete(id: UUID) async throws {}
}

private actor SequencedCalendarEventProvider: CalendarEventProvider {
    let firstStatus: CalendarAuthStatus
    let firstEvents: [CalendarEventItem]
    let laterStatus: CalendarAuthStatus
    let laterEvents: [CalendarEventItem]
    let firstDelayNanoseconds: UInt64
    private var fetchCount = 0

    init(
        firstStatus: CalendarAuthStatus,
        firstEvents: [CalendarEventItem],
        laterStatus: CalendarAuthStatus,
        laterEvents: [CalendarEventItem],
        firstDelayNanoseconds: UInt64
    ) {
        self.firstStatus = firstStatus
        self.firstEvents = firstEvents
        self.laterStatus = laterStatus
        self.laterEvents = laterEvents
        self.firstDelayNanoseconds = firstDelayNanoseconds
    }

    var authStatus: CalendarAuthStatus {
        get async { fetchCount == 0 ? firstStatus : laterStatus }
    }

    func requestAccess() async -> CalendarAuthStatus { laterStatus }

    func events(from start: Date, to end: Date) async throws -> [CalendarEventItem] {
        fetchCount += 1
        if fetchCount == 1 {
            try await Task.sleep(nanoseconds: firstDelayNanoseconds)
            return firstEvents
        }
        return laterEvents
    }
}
