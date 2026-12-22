import SwiftUI
import DuoPlannerCore

struct RootShellView: View {
    var router: PlannerRouter
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #if DEBUG
    @State private var postureOverride: DisplayPostureOverride = .automatic
    #endif

    var body: some View {
        GeometryReader { proxy in
            let posture = derivedPosture(size: proxy.size)
            VStack(spacing: 8) {
                chrome
                workspace
            }
            .environment(\.displayPosture, posture)
        }
        .padding(8)
        .accessibilityIdentifier("root-shell")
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

    private var chrome: some View {
        VStack(alignment: .leading, spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(TimeframeLevel.allCases, id: \.self) { level in
                        Button(level.rawValue) { router.jump(to: samplePeriod(for: level)) }
                            .buttonStyle(.bordered)
                    }
                }
            }
            HStack {
                Button("Back") { router.back() }
                Button("Anchor") { router.setScrollAnchor("row-3") }
                #if DEBUG
                Button("Fold") { postureOverride = .folded }
                Button("Unfold") { postureOverride = .unfolded }
                Button("Auto") { postureOverride = .automatic }
                #endif
            }
        }
    }

    @ViewBuilder
    private var workspace: some View {
        switch router.mode {
        case .spread:
            TwoPageSpreadShell {
                spreadPane(title: "Left")
            } right: {
                spreadPane(title: "Right")
            }
        case .goalTree(let focused):
            goalTreePane(focusedGoalID: focused)
        }
    }

    private func spreadPane(title: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(title) · \(router.activeSpread.rawValue)")
            Text("Selected: \(router.selectedGoalID?.uuidString ?? "none")")
            Text("Anchor: \(router.currentScrollAnchor ?? "none")")
            Button("Open demo goal") { router.openGoal(demoGoal) }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(8)
        .background(.thinMaterial)
    }

    private func goalTreePane(focusedGoalID: UUID?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Goal Tree")
            Text("Focused: \(focusedGoalID?.uuidString ?? "none")")
            Button("Show on Spread") { router.showOnSpread(demoGoal) }
            Button("Back") { router.back() }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(8)
    }

    private var demoGoal: Goal {
        Goal(id: Self.demoGoalID, title: "Demo goal", periodKey: router.activeSpread)
    }

    private static let demoGoalID = UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE") ?? UUID()

    private func samplePeriod(for level: TimeframeLevel) -> PeriodKey {
        switch level {
        case .life: .life
        case .year: PeriodKey(rawValue: "2026") ?? .life
        case .quarter: PeriodKey(rawValue: "2026-Q2") ?? .life
        case .month: PeriodKey(rawValue: "2026-04") ?? .life
        case .week: PeriodKey(rawValue: "2026-W16") ?? .life
        case .day: PeriodKey(rawValue: "2026-04-15") ?? .life
        }
    }
}
