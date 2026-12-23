import SwiftUI
import DuoPlannerCore

struct RootShellView: View {
    @Bindable var router: PlannerRouter
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.modelContext) private var modelContext
    @State private var session: SpreadSession?
    #if DEBUG
    @State private var postureOverride: DisplayPostureOverride = .automatic
    #endif

    var body: some View {
        let currentSession = session
        TabView(selection: $router.selectedTab) {
            Tab(PlannerTab.today.title, systemImage: PlannerTab.today.symbolName, value: PlannerTab.today) {
                postured(.today) {
                    TwoPageSpreadShell {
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
        .background(TabPlaceholderView.canvas)
        #if DEBUG
        .overlay(alignment: .topTrailing) { postureControls }
        #endif
        .task(id: router.activeSpread) {
            if session == nil {
                session = SpreadSession(
                    repository: SwiftDataGoalRepository(context: modelContext),
                    calendar: EventKitCalendarProvider()
                )
            }
            await session?.load(period: router.activeSpread)
        }
    }

    private func postured<Content: View>(_ tab: PlannerTab, @ViewBuilder content: () -> Content) -> some View {
        let content = content()
        return GeometryReader { proxy in
            content.environment(\.displayPosture, derivedPosture(size: proxy.size))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("tab-\(tab.rawValue)")
    }

    private func derivedPosture(size: CGSize) -> DisplayPosture {
        #if DEBUG
        DisplayPosture.derive(
            size: size,
            horizontalSizeClass: horizontalSizeClass,
            leftRatio: router.activeSpread.level.spreadLeftRatio,
            override: postureOverride
        )
        #else
        DisplayPosture.derive(
            size: size,
            horizontalSizeClass: horizontalSizeClass,
            leftRatio: router.activeSpread.level.spreadLeftRatio
        )
        #endif
    }

    #if DEBUG
    @ViewBuilder
    private var postureControls: some View {
        if ProcessInfo.processInfo.arguments.contains("-postureControls") {
            Menu {
                Button("Fold") { postureOverride = .folded }
                Button("Unfold") { postureOverride = .unfolded }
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
        if let session, router.activeSpread.level == .day || router.activeSpread.level == .week {
            DayWeekLeftPane(period: router.activeSpread, session: session, router: router)
        } else if let session {
            HigherLevelLeftPane(session: session, router: router)
        } else {
            TabPlaceholderView.canvas.ignoresSafeArea()
        }
    }

    @ViewBuilder
    private func rightPane(session: SpreadSession?) -> some View {
        if let session {
            SpreadGoalsPane(period: router.activeSpread, session: session, router: router)
        } else {
            TabPlaceholderView.canvas.ignoresSafeArea()
        }
    }
}
