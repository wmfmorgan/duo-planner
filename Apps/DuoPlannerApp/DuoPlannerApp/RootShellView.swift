import SwiftUI
import DuoPlannerCore

struct RootShellView: View {
    @Bindable var router: PlannerRouter
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @State private var session: SpreadSession?
    @State private var taskRepository: SwiftDataTaskRepository?
    @State private var todayPeriod: PeriodKey
    @State private var currentNow: Date
    private let nowOverride: Date?
    private let calendarProvider: any CalendarEventProvider
    #if DEBUG
    @State private var postureOverride: DisplayPostureOverride

    init(router: PlannerRouter, postureOverride: DisplayPostureOverride = .automatic, now: Date? = nil, timeZone: TimeZone = .current, calendarProvider: any CalendarEventProvider = EventKitCalendarProvider()) {
        self.router = router
        self.nowOverride = now
        self.calendarProvider = calendarProvider
        let resolvedNow = now ?? Date()
        _postureOverride = State(initialValue: postureOverride)
        _currentNow = State(initialValue: resolvedNow)
        _todayPeriod = State(initialValue: PeriodKey.day(containing: resolvedNow, timeZone: timeZone))
    }
    #else
    init(router: PlannerRouter, now: Date? = nil, timeZone: TimeZone = .current, calendarProvider: any CalendarEventProvider = EventKitCalendarProvider()) {
        self.router = router
        self.nowOverride = now
        self.calendarProvider = calendarProvider
        let resolvedNow = now ?? Date()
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
                postured(.goals) { TabPlaceholderView(tab: .goals) }
            }
            Tab(PlannerTab.tasks.title, systemImage: PlannerTab.tasks.symbolName, value: PlannerTab.tasks) {
                postured(.tasks) { TabPlaceholderView(tab: .tasks) }
            }
            Tab(PlannerTab.vision.title, systemImage: PlannerTab.vision.symbolName, value: PlannerTab.vision) {
                postured(.vision) { TabPlaceholderView(tab: .vision) }
            }
        }
        #if DEBUG
        .overlay(alignment: .topTrailing) { postureControls }
        #endif
        .task(id: todayPeriod) {
            if taskRepository == nil { taskRepository = SwiftDataTaskRepository(context: modelContext) }
            if session == nil {
                session = SpreadSession(
                    repository: SwiftDataGoalRepository(context: modelContext),
                    calendar: calendarProvider
                )
            }
            await session?.load(period: todayPeriod)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                currentNow = nowOverride ?? Date()
                let next = PeriodKey.day(containing: currentNow, timeZone: .current)
                if next == todayPeriod {
                    Task { await session?.load(period: todayPeriod) }
                } else {
                    todayPeriod = next
                }
            }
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
        if let session, let taskRepository {
            TodayGoalsTasksPane(period: todayPeriod, session: session, taskRepository: taskRepository)
        }
    }
}
