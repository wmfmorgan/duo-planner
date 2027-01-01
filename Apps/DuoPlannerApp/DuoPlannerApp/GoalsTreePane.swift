import SwiftUI
import DuoPlannerCore

struct GoalsTreePane: View {
    @Bindable var router: PlannerRouter
    var session: SpreadSession
    var period: PeriodKey
    var twoPanes: Bool
    @Environment(\.displayPosture) private var posture
    @State private var pillOffset: CGFloat = 0
    @State private var quickAddTitle = ""

    var body: some View {
        let rows = GoalTreeOutline.rows(in: session.catalog)
        let narrow = twoPanes && (posture.paneWidth(.first) ?? 320) < DisplayPosture.narrowPaneWidth
        let inset: CGFloat = (narrow || !twoPanes) ? 20 : 24
        VStack(alignment: .leading, spacing: 12) {
            Text("Goals").font(twoPanes ? .largeTitle.bold() : .title.bold()).foregroundStyle(TodayInk.primary)
                .accessibilityIdentifier("goals-pane-title").todayMeasured("goals-pane-title")
            pillStrip(rows: rows)
            quickAdd(narrow: narrow)
            // ScrollViewReader handles programmatic pill jumps and restored anchors without scrollPosition binding conflicts.
            ScrollViewReader { proxy in
                ScrollView {
                    Group { if rows.isEmpty { empty } else { tree(rows, narrow: narrow) } }
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 16)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onAppear { if let anchor = router.goalsTreeScrollAnchor { proxy.scrollTo(anchor, anchor: .top) } }
                .onChange(of: router.goalsTreeScrollAnchor) { _, anchor in if let anchor { proxy.scrollTo(anchor, anchor: .top) } }
            }
        }
        .padding(.horizontal, inset).padding(.top, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(TabPlaceholderView.canvas)
    }

    private func pillStrip(rows: [GoalTreeRow]) -> some View {
        let items: [(String, TimeframeLevel?)] = [("All", nil), ("Life", .life), ("Year", .year), ("Qtr", .quarter), ("Month", .month), ("Week", .week), ("Day", .day)]
        return ScrollViewReader { pillProxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(items.enumerated()), id: \.offset) { _, item in pill(item.0, item.1, rows).id(item.0) }
                }.padding(.trailing, 20)
            }
            .onChange(of: router.goalsTimeframe) { _, _ in pillProxy.scrollTo(selectedPill, anchor: .center) }
            .onAppear { pillProxy.scrollTo(selectedPill, anchor: .center) }
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.x } action: { _, x in pillOffset = x }
        }
        .overlay(alignment: .leading) { if pillOffset > 1 { fade(true, false) } }
        .overlay(alignment: .trailing) { fade(false, twoPanes && posture.isNarrowTwoPane) }
        .frame(maxWidth: .infinity).frame(height: 44).clipped()
        .accessibilityElement(children: .contain).accessibilityIdentifier("goals-pills")
    }

    private func fade(_ leading: Bool, _ strong: Bool) -> some View {
        LinearGradient(colors: [TabPlaceholderView.canvas.opacity(strong ? 1 : 0.85), .clear], startPoint: leading ? .leading : .trailing, endPoint: leading ? .trailing : .leading).frame(width: strong ? 28 : 16).allowsHitTesting(false).accessibilityHidden(true)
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
                GoalsTreeRow(row: row, catalog: session.catalog, selected: router.selectedGoalID == row.goal.id, twoPanes: twoPanes, narrow: narrow, onSelect: { router.selectGoal(id: row.goal.id) }, onStatus: { status in Task { await session.setStatus(row.goal, to: status, period: period) } })
            }
        }
        .padding(.horizontal, GoalsTreeRow.cardInset(narrow: narrow)).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous).inset(by: 1)).todayCard()
        .accessibilityElement(children: .contain).accessibilityIdentifier("goals-tree-card").todayMeasured("goals-tree-card")
    }

    private func quickAdd(narrow: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "plus").foregroundStyle(TodayInk.accent).accessibilityHidden(true)
            TextField("", text: $quickAddTitle, prompt: Text("Add goal…").foregroundStyle(TodayInk.tertiary))
                .frame(minHeight: 44).submitLabel(.done).onSubmit(submitQuickAdd)
                .accessibilityLabel("Add goal")
                .accessibilityIdentifier("goals-quick-add-field").todayMeasured("goals-quick-add-field")
        }
        .padding(.horizontal, GoalsTreeRow.cardInset(narrow: narrow)).frame(minHeight: 44).todayCard()
        .accessibilityElement(children: .contain).accessibilityIdentifier("goals-quick-add").todayMeasured("goals-quick-add")
    }

    private func submitQuickAdd() {
        let title = quickAddTitle
        let defaults = GoalEditing.rootDefaults(selectedPill: router.goalsTimeframe, today: period)
        Task {
            guard let created = await session.addTreeGoal(title: title, periodKey: defaults.period, refreshPeriod: period) else { return }
            quickAddTitle = ""
            router.goalsTreeScrollAnchor = created.id.uuidString
            if twoPanes { router.selectGoal(id: created.id) } else { router.selectedGoalID = created.id }
        }
    }

    private var empty: some View {
        VStack(spacing: 8) {
            Text("No goals yet").font(.headline).foregroundStyle(TodayInk.primary).multilineTextAlignment(.center)
            Text("Add a goal above to start your tree.").font(.subheadline).foregroundStyle(TodayInk.secondary).multilineTextAlignment(.center)
        }.frame(maxWidth: .infinity).padding(.vertical, 32).accessibilityElement(children: .contain).accessibilityIdentifier("goals-empty").todayMeasured("goals-empty")
    }
}
