import EventKit
import SwiftUI
import UIKit
import DuoPlannerCore

struct PlannerProviders {
    var calendar: any CalendarEventProvider
    var reminders: ReminderSource?

    @MainActor
    static func eventKit() -> PlannerProviders {
        let store = EKEventStore()
        return PlannerProviders(
            calendar: EventKitCalendarProvider(store: store),
            reminders: ReminderSource(
                provider: EventKitReminderProvider(store: store),
                lists: UserDefaultsReminderListSelectionStore()
            )
        )
    }

    static func stub() -> PlannerProviders {
        PlannerProviders(
            calendar: StubCalendarEventProvider(status: .denied),
            reminders: nil
        )
    }

    #if DEBUG
    static func stubTodayReminders(chooseLists: Bool = false, overdue: Bool = false) -> PlannerProviders {
        let day = PeriodKey.day(containing: Date(), timeZone: .current)
        let start = day.dateInterval()?.start ?? Date()
        var reminders = [ReminderItem(id: "milk", title: "Milk", listID: "list-a", due: .timed(start.addingTimeInterval(17 * 3_600)))]
        if overdue {
            reminders.append(ReminderItem(id: "call", title: "Call", listID: "list-a", due: .timed(start.addingTimeInterval(-7 * 3_600))))
        }
        return PlannerProviders(
            calendar: StubCalendarEventProvider(status: .notDetermined),
            reminders: ReminderSource(
                provider: StubTodayReminderProvider(
                    lists: [ReminderList(id: "list-a", title: "Personal")],
                    reminders: reminders
                ),
                lists: InMemoryUIReminderListSelectionStore(selectedIDs: chooseLists ? [] : ["list-a"])
            )
        )
    }
    #endif
}

#if DEBUG
final class InMemoryUIReminderListSelectionStore: ReminderListSelectionStore {
    var selectedIDs: [String]
    init(selectedIDs: [String] = []) { self.selectedIDs = selectedIDs }
    func setSelectedIDs(_ selectedIDs: [String]) { self.selectedIDs = selectedIDs }
}

actor StubTodayReminderProvider: ReminderProvider {
    var storedLists: [ReminderList]
    var storedReminders: [ReminderItem]

    init(lists: [ReminderList], reminders: [ReminderItem]) {
        self.storedLists = lists
        self.storedReminders = reminders
    }

    var authStatus: ReminderAuthStatus { get async { .fullAccess } }

    func requestAccess() async -> ReminderAuthStatus { .fullAccess }

    func reminders(listIDs: [String], on day: PeriodKey) async throws -> [ReminderItem] {
        let allowed = Set(listIDs)
        return storedReminders.filter { allowed.contains($0.listID) }
    }

    func setCompleted(id: String, _ completed: Bool) async throws {
        guard let index = storedReminders.firstIndex(where: { $0.id == id }) else { return }
        storedReminders[index].isCompleted = completed
        storedReminders[index].completionDate = completed ? Date() : nil
    }

    func lists() async throws -> [ReminderList] { storedLists }
}
#endif

enum TodayDayRefresh {
    static func period(now: Date, timeZone: TimeZone) -> PeriodKey {
        PeriodKey.day(containing: now, timeZone: timeZone)
    }

    static func nextMidnight(after now: Date, timeZone: TimeZone) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))
    }
}

struct RootShellView: View {
    @Bindable var router: PlannerRouter
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @State private var session: SpreadSession?
    @State private var todayPeriod: PeriodKey
    @State private var currentNow: Date
    @State private var eventStoreReload: Task<Void, Never>?
    private let clock: () -> Date
    private let timeZone: TimeZone
    private let calendarProvider: any CalendarEventProvider
    private let reminders: ReminderSource?
    #if DEBUG
    @State private var postureOverride: DisplayPostureOverride

    init(
        router: PlannerRouter,
        postureOverride: DisplayPostureOverride = .automatic,
        now: Date? = nil,
        clock: (() -> Date)? = nil,
        timeZone: TimeZone = .current,
        providers: PlannerProviders
    ) {
        self.router = router
        self.clock = clock ?? { now ?? Date() }
        self.timeZone = timeZone
        self.calendarProvider = providers.calendar
        self.reminders = providers.reminders
        let resolvedNow = self.clock()
        _postureOverride = State(initialValue: postureOverride)
        _currentNow = State(initialValue: resolvedNow)
        _todayPeriod = State(initialValue: PeriodKey.day(containing: resolvedNow, timeZone: timeZone))
    }
    #else
    init(
        router: PlannerRouter,
        now: Date? = nil,
        clock: (() -> Date)? = nil,
        timeZone: TimeZone = .current,
        providers: PlannerProviders
    ) {
        self.router = router
        self.clock = clock ?? { now ?? Date() }
        self.timeZone = timeZone
        self.calendarProvider = providers.calendar
        self.reminders = providers.reminders
        let resolvedNow = self.clock()
        _currentNow = State(initialValue: resolvedNow)
        _todayPeriod = State(initialValue: PeriodKey.day(containing: resolvedNow, timeZone: timeZone))
    }
    #endif

    var body: some View {
        // Reading session here makes Today draw at launch; todayDrawsContentAfterLaunch covers it.
        let currentSession = session
        TabView(selection: $router.selectedTab) {
            Tab(PlannerTab.today.title, systemImage: PlannerTab.today.symbolName, value: PlannerTab.today) {
                postured(.today) {
                    TodaySpreadView(period: todayPeriod, router: router, session: currentSession, now: currentNow) {
                        leftPane(session: currentSession)
                    } right: {
                        rightPane(session: currentSession)
                    }
                }
            }
            Tab(PlannerTab.goals.title, systemImage: PlannerTab.goals.symbolName, value: PlannerTab.goals) {
                postured(.goals) {
                    if let currentSession {
                        GoalsSpreadView(router: router, session: currentSession, period: todayPeriod)
                    } else {
                        GoalsSessionPlaceholder()
                    }
                }
            }
            Tab(PlannerTab.tasks.title, systemImage: PlannerTab.tasks.symbolName, value: PlannerTab.tasks) {
                postured(.tasks) { TabPlaceholderView(tab: .tasks) }
            }
            Tab(PlannerTab.vision.title, systemImage: PlannerTab.vision.symbolName, value: PlannerTab.vision) {
                postured(.vision) {
                    NavigationStack {
                        PlannerSettingsView(session: currentSession, period: todayPeriod)
                    }
                }
            }
        }
        .environment(router)
        #if DEBUG
        .overlay(alignment: .bottomTrailing) { postureControls }
        #endif
        .task(id: todayPeriod) {
            if session == nil {
                session = SpreadSession(
                    repository: SwiftDataGoalRepository(context: modelContext),
                    calendar: calendarProvider,
                    rollover: DefaultRolloverService(store: SwiftDataRolloverStore(context: modelContext)),
                    reminders: reminders
                )
            }
            await session?.load(period: todayPeriod)
            #if DEBUG
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-uiTesting") && args.contains("-presentRolloverReview") {
                router.present(.rolloverReview)
            }
            #endif
        }
        .task { await watchMidnight() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refreshFromClock() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            refreshFromClock()
        }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
            eventStoreReload?.cancel()
            eventStoreReload = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }
                await session?.reloadExternal(period: todayPeriod)
            }
        }
        .sheet(isPresented: Binding(
            get: { router.presentedSheet == .rolloverReview },
            set: { if !$0 { router.dismissSheet() } }
        )) {
            if let session {
                TodayRolloverReviewSheet(period: todayPeriod, session: session, router: router)
                    .presentationDetents([.large])
            }
        }
        .sheet(isPresented: Binding(
            get: { router.presentedSheet == .reminderLists },
            set: { if !$0 { router.dismissSheet() } }
        )) {
            if let session {
                ReminderListPickerView(
                    session: session,
                    period: todayPeriod,
                    presentation: .sheet,
                    router: router
                )
                .presentationDetents([.large])
            }
        }
    }

    private func refreshFromClock() {
        currentNow = clock()
        let next = TodayDayRefresh.period(now: currentNow, timeZone: timeZone)
        if next == todayPeriod {
            Task { await session?.load(period: todayPeriod) }
        } else {
            todayPeriod = next
        }
    }

    private func watchMidnight() async {
        while !Task.isCancelled {
            let now = clock()
            let midnight = TodayDayRefresh.nextMidnight(after: now, timeZone: timeZone) ?? now.addingTimeInterval(60)
            let delay = max(midnight.timeIntervalSince(now), 1)
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            refreshFromClock()
        }
    }

    private func postured<Content: View>(_ tab: PlannerTab, @ViewBuilder content: () -> Content) -> some View {
        let content = content()
        return GeometryReader { proxy in
            content.environment(\.displayPosture, derivedPosture(proxy: proxy))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("tab-\(tab.rawValue)")
    }

    private func derivedPosture(proxy: GeometryProxy) -> DisplayPosture {
        let bounds = CGRect(origin: .zero, size: proxy.size)
        let division = activeDivision(in: proxy)
        #if DEBUG
        return DisplayPosture.derive(
            contentBounds: bounds,
            horizontalSizeClass: horizontalSizeClass,
            division: division,
            override: postureOverride
        )
        #else
        return DisplayPosture.derive(
            contentBounds: bounds,
            horizontalSizeClass: horizontalSizeClass,
            division: division
        )
        #endif
    }

    private func activeDivision(in proxy: GeometryProxy) -> CGRect? {
        if #available(iOS 27.1, *) {
            return proxy.reservedRegions(kind: .division).first?.frame
        }
        return nil
    }

    #if DEBUG
    @ViewBuilder
    private var postureControls: some View {
        if ProcessInfo.processInfo.arguments.contains("-postureControls") {
            Menu {
                Button("Fold") { postureOverride = .folded }
                Button("Unfold") { postureOverride = .unfolded }
                Button("Vertical") { postureOverride = .verticalDivision }
                Button("Horizontal") { postureOverride = .horizontalDivision }
                Button("Auto") { postureOverride = .automatic }
            } label: {
                Image(systemName: "rectangle.split.2x1")
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Posture")
        }
    }
    #endif

    @ViewBuilder
    private func leftPane(session: SpreadSession?) -> some View {
        if let session {
            TodayCalendarTimelinePane(period: todayPeriod, session: session, now: currentNow)
        }
    }

    @ViewBuilder
    private func rightPane(session: SpreadSession?) -> some View {
        if let session {
            TodayGoalsTasksPane(
                period: todayPeriod,
                session: session
            )
        }
    }
}

