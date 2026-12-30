import SwiftUI
import DuoPlannerCore
struct GoalsTreePane: View {
    @Bindable var router: PlannerRouter
    var session: SpreadSession
    var period: PeriodKey
    var twoPanes: Bool
    @Environment(\.displayPosture) private var posture
    var body: some View {
        let rows = GoalTreeOutline.rows(in: session.catalog)
        let narrow = twoPanes && (posture.paneWidth(.first) ?? 320) < DisplayPosture.narrowPaneWidth
        let inset: CGFloat = (narrow || !twoPanes) ? 20 : 24
        VStack(alignment: .leading, spacing: 12) {
            Text("Goals").font(twoPanes ? .largeTitle.bold() : .title.bold()).foregroundStyle(TodayInk.primary)
                .padding(.horizontal, inset).accessibilityIdentifier("goals-pane-title").todayMeasured("goals-pane-title")
            pillStrip(rows: rows, inset: inset)
            ScrollViewReader { proxy in
                ScrollView {
                    Group { if rows.isEmpty { empty } else { tree(rows, narrow: narrow) } }.padding(.horizontal, inset).padding(.bottom, 16)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onAppear { if let anchor = router.goalsTreeScrollAnchor { proxy.scrollTo(anchor, anchor: .top) } }
                .onChange(of: router.goalsTreeScrollAnchor) { _, anchor in if let anchor { proxy.scrollTo(anchor, anchor: .top) } }
            }
        }.padding(.top, 16).background(TabPlaceholderView.canvas)
    }
    private func pillStrip(rows: [GoalTreeRow], inset: CGFloat) -> some View {
        let items: [(String, TimeframeLevel?)] = [("All", nil), ("Life", .life), ("Year", .year), ("Qtr", .quarter), ("Month", .month), ("Week", .week), ("Day", .day)]
        return ScrollViewReader { pillProxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(items.enumerated()), id: \.offset) { _, item in pill(item.0, item.1, rows).id(item.0) }
                }.padding(.trailing, 20)
            }
            .overlay(alignment: .trailing) {
                LinearGradient(colors: [.clear, TabPlaceholderView.canvas], startPoint: .leading, endPoint: .trailing).frame(width: 24).allowsHitTesting(false)
            }
            .onChange(of: router.goalsTimeframe) { _, _ in pillProxy.scrollTo(selectedPill, anchor: .center) }
            .onAppear { pillProxy.scrollTo(selectedPill, anchor: .center) }
        }
        .frame(height: 44).clipped().padding(.horizontal, inset)
        .accessibilityElement(children: .contain).accessibilityIdentifier("goals-pills")
    }
    private var selectedPill: String {
        switch router.goalsTimeframe { case nil: "All"; case .life: "Life"; case .year: "Year"; case .quarter: "Qtr"; case .month: "Month"; case .week: "Week"; case .day: "Day" }
    }
    private func pill(_ title: String, _ level: TimeframeLevel?, _ rows: [GoalTreeRow]) -> some View {
        let selected = router.goalsTimeframe == level
        let spoken = level.map(GoalTreeOutline.levelName) ?? "All"
        return Button {
            router.goalsTimeframe = level
            if let index = GoalTreeOutline.jumpIndex(for: level, in: rows) { router.goalsTreeScrollAnchor = rows[index].goal.id.uuidString }
            else if let level { AccessibilityNotification.Announcement(GoalTreeOutline.missingLevelAnnouncement(for: level)).post() }
        } label: {
            TodayCopy.text(title).font(.subheadline.weight(.semibold)).foregroundStyle(selected ? Color.white : TodayInk.secondary)
                .fixedSize(horizontal: true, vertical: false).padding(.horizontal, 12).frame(minWidth: 44, minHeight: 44)
                .background(selected ? TodayInk.accent : TodayInk.quietFill, in: Capsule())
        }
        .accessibilityLabel(spoken).accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint(level == nil ? "Scrolls to the top of the goals." : "Scrolls to the first \(spoken) goal.")
        .accessibilityIdentifier("goals-pill-\(title)").todayMeasured("goals-pill-\(title)")
    }
    private func tree(_ rows: [GoalTreeRow], narrow: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 { TodayInk.hairline.frame(height: 1) }
                GoalsTreeRow(row: row, catalog: session.catalog, selected: router.selectedGoalID == row.goal.id, twoPanes: twoPanes, narrow: narrow, onSelect: { router.selectedGoalID = row.goal.id }, onStatus: { status in Task { await session.setStatus(row.goal, to: status, period: period) } })
            }
        }
        .padding(.horizontal, narrow ? 12 : 16).padding(.vertical, 8).todayCard()
        .accessibilityElement(children: .contain).accessibilityIdentifier("goals-tree-card").todayMeasured("goals-tree-card")
    }
    private var empty: some View {
        VStack(spacing: 8) {
            Text("No goals yet").font(.headline).foregroundStyle(TodayInk.primary)
            Text("Goals you add will show up here.").font(.subheadline).foregroundStyle(TodayInk.secondary)
        }.frame(maxWidth: .infinity).padding(.vertical, 32).accessibilityElement(children: .combine).accessibilityIdentifier("goals-empty")
    }
}
