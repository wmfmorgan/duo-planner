import SwiftUI
import DuoPlannerCore

struct GoalsSpreadView: View {
    @Bindable var router: PlannerRouter
    var session: SpreadSession
    var period: PeriodKey
    @Environment(\.displayPosture) private var posture
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if posture == .folded { folded } else { unfolded }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity).background(TabPlaceholderView.canvas.ignoresSafeArea())
        .environment(\.todayRequestedTypeSize, dynamicTypeSize).environment(\.todayNarrowTwoPane, posture.isNarrowTwoPane)
        .dynamicTypeSize(...(posture.isNarrowTwoPane ? TodayTypeCap.narrowCap : DynamicTypeSize.accessibility5))
        .onChange(of: posture) { old, new in
            if new == .folded, old != .folded, let id = router.selectedGoalID { router.setPath([.goalInspector(id)], for: .goals) }
        }
    }

    private var folded: some View {
        NavigationStack(path: goalsPath) {
            tree(false)
                .navigationTitle("Goals")
                .toolbar(.hidden, for: .navigationBar) // The pane draws the title; this one only names the back button.
                .navigationDestination(for: PlannerRoute.self) { route in
                    if case .goalInspector(let id) = route {
                        GoalInspectorView(router: router, session: session, period: period, goalID: id)
                            .navigationBarTitleDisplayMode(.inline)
                    }
                }
        }
    }

    private var unfolded: some View {
        TwoPageSpreadShell { tree(true) } right: {
            if let id = router.selectedGoalID {
                // Hosted as in one pane: as the pane's only child, the inspector would take on the pane's own identifier.
                NavigationStack {
                    GoalInspectorView(router: router, session: session, period: period, goalID: id)
                        .toolbar(.hidden, for: .navigationBar)
                }
            } else {
                GoalsSelectGoalPlaceholder()
            }
        }
    }

    private func tree(_ twoPanes: Bool) -> some View {
        GoalsTreePane(router: router, session: session, period: period, twoPanes: twoPanes)
    }

    private var goalsPath: Binding<[PlannerRoute]> {
        Binding(get: { router.path(for: .goals) }, set: { router.setPath($0, for: .goals) })
    }
}
