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
        #expect(await fixture.waitUntilIdentifier("reminder-lists-footer"))
        let row = try #require(fixture.measuredFrame("reminder-list-row-list-a"))
        #expect(row.height >= 44 - 0.01)
    }

    @Test func togglingAListUpdatesTheSelectionStore() async throws {
        let fixture = try await makePickerFixture(
            lists: [ReminderList(id: "list-a", title: "Personal")],
            selectedIDs: []
        )
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("reminder-list-row-list-a"))
        #expect(fixture.store.selectedIDs.isEmpty)
        fixture.session.toggleReminderListSelection("list-a")
        #expect(fixture.store.selectedIDs == ["list-a"])
        fixture.session.toggleReminderListSelection("list-a")
        #expect(fixture.store.selectedIDs.isEmpty)
    }

    @Test func emptyStateRendersWhenRemindersHasNoLists() async throws {
        let fixture = try await makePickerFixture(lists: [])
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("reminder-lists-empty-title"))
        #expect(await fixture.waitUntilIdentifier("reminder-lists-empty-body"))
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
            firstStatus: .denied,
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

    @Test func settingsRemindersRowShowsOnTheVisionTab() async throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let schema = Schema(versionedSchema: DuoPlannerSchemaV3.self)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: DuoPlannerMigrationPlan.self,
            configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        )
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
    lists: [ReminderList],
    selectedIDs: [String] = []
) async throws -> PickerFixture {
    let day = try #require(PeriodKey(rawValue: "2026-04-15"))
    let store = InMemoryAppReminderListSelectionStore(selectedIDs: selectedIDs)
    let session = SpreadSession(
        repository: EmptyPickerGoalRepository(),
        calendar: StubCalendarEventProvider(status: .denied),
        reminders: ReminderSource(
            provider: FakePickerReminderProvider(lists: lists),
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

    init(lists: [ReminderList]) {
        self.storedLists = lists
    }

    var authStatus: ReminderAuthStatus { get async { .fullAccess } }

    func requestAccess() async -> ReminderAuthStatus { .fullAccess }

    func reminders(listIDs: [String], on day: PeriodKey) async throws -> [ReminderItem] { [] }

    func setCompleted(id: String, _ completed: Bool) async throws {}

    func lists() async throws -> [ReminderList] { storedLists }
}

private actor EmptyPickerGoalRepository: GoalRepository {
    func goals(for periodKey: PeriodKey) async throws -> [Goal] { [] }
    func allGoals() async throws -> [Goal] { [] }
    func goal(id: UUID) async throws -> Goal? { nil }
    func descendants(of id: UUID) async throws -> [Goal] { [] }
    func ancestors(of id: UUID) async throws -> [Goal] { [] }
    func save(_ goal: Goal) async throws {}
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
