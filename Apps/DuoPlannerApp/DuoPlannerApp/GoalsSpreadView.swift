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
            if new == .folded, old != .folded, let id = router.selectedGoalID {
                var path: [PlannerRoute] = [.goalInspector(id)]
                if router.activeEditorID == id { path.append(.goalEditor(id)) }
                router.setPath(path, for: .goals)
            }
        }
        .onChange(of: router.path(for: .goals)) { _, path in
            guard posture == .folded, router.activeEditorID != nil else { return }
            let editing = path.contains { $0.isGoalEditor }
            if !editing { router.closeGoalEditor() }
        }
    }

    private var folded: some View {
        NavigationStack(path: goalsPath) {
            tree(false)
                .navigationTitle("Goals")
                .toolbar(.hidden, for: .navigationBar) // The pane draws the title; this one only names the back button.
                .navigationDestination(for: PlannerRoute.self) { route in
                    switch route {
                    case .goalInspector(let id):
                        GoalInspectorView(router: router, session: session, period: period, goalID: id)
                            .navigationBarTitleDisplayMode(.inline)
                    case .goalEditor(let id):
                        GoalEditorView(
                            router: router, session: session, period: period, goalID: id, showsInlineHeader: false
                        )
                    case .taskInspector:
                        // Goals stack never hosts task routes.
                        let _ = assertionFailure("Goals navigation stack received a taskInspector route.")
                        EmptyView()
                    }
                }
        }
    }

    private var unfolded: some View {
        TwoPageSpreadShell { tree(true) } right: {
            if let id = router.selectedGoalID {
                // Hosted as in one pane: as the pane's only child, the inspector would take on the pane's own identifier.
                NavigationStack {
                    if router.activeEditorID == id {
                        GoalEditorView(
                            router: router, session: session, period: period, goalID: id, showsInlineHeader: true
                        )
                        .toolbar(.hidden, for: .navigationBar)
                    } else {
                        GoalInspectorView(router: router, session: session, period: period, goalID: id)
                            .toolbar(.hidden, for: .navigationBar)
                    }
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
