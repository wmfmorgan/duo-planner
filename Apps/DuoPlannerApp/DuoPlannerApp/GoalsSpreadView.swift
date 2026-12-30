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
            if posture == .folded { tree(false) }
            else { TwoPageSpreadShell { tree(true) } right: { inspectorStub } }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TabPlaceholderView.canvas.ignoresSafeArea())
        .environment(\.todayRequestedTypeSize, dynamicTypeSize)
        .environment(\.todayNarrowTwoPane, posture.isNarrowTwoPane)
        .dynamicTypeSize(typeCap)
    }

    private var typeCap: PartialRangeThrough<DynamicTypeSize> {
        ...(posture.isNarrowTwoPane ? TodayTypeCap.narrowCap : DynamicTypeSize.accessibility5)
    }

    private func tree(_ twoPanes: Bool) -> some View {
        GoalsTreePane(router: router, session: session, period: period, twoPanes: twoPanes)
    }

    @ViewBuilder private var inspectorStub: some View {
        // Interim 1a stub: full inspector ships in PR 1b.
        if let id = router.selectedGoalID, let goal = session.catalog.first(where: { $0.id == id }) {
            VStack(alignment: .leading, spacing: 8) {
                Text(goal.title).font(.title2.weight(.semibold)).foregroundStyle(TodayInk.primary)
                Text(GoalTreeOutline.levelName(goal.level)).font(.caption.weight(.semibold)).foregroundStyle(TodayInk.secondary)
            }
            .padding(24).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .accessibilityIdentifier("goals-selected-stub")
        } else {
            Text("Select a goal").font(.headline).foregroundStyle(TodayInk.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier("goals-select-placeholder").todayMeasured("goals-select-placeholder")
        }
    }
}
