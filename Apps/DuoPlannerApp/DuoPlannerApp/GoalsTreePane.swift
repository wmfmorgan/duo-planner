import SwiftUI
import DuoPlannerCore

struct GoalsTreePane: View {
    @Bindable var router: PlannerRouter
    var session: SpreadSession
    var period: PeriodKey
    var twoPanes: Bool
    @Environment(\.displayPosture) private var posture
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let rows = GoalTreeOutline.rows(in: session.catalog)
        let width = posture.paneWidth(.first) ?? CGFloat(320)
        let narrow = twoPanes && width < DisplayPosture.narrowPaneWidth
        let _ = dynamicTypeSize
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Goals").font(twoPanes ? .largeTitle.bold() : .title.bold()).foregroundStyle(TodayInk.primary)
                        .accessibilityIdentifier("goals-pane-title").todayMeasured("goals-pane-title")
                    pills(rows: rows, proxy: proxy, narrow: narrow)
                    if rows.isEmpty { empty } else { tree(rows, narrow: narrow) }
                }
                .padding(.horizontal, horizontalInset(narrow: narrow)).padding(.vertical, 16)
            }
            .onAppear { if let anchor = router.goalsTreeScrollAnchor { proxy.scrollTo(anchor, anchor: .top) } }
        }
        .background(TabPlaceholderView.canvas)
    }

    private func horizontalInset(narrow: Bool) -> CGFloat { (narrow || !twoPanes) ? 20 : 24 }

    private func pills(rows: [GoalTreeRow], proxy: ScrollViewProxy, narrow: Bool) -> some View {
        let items: [(String, TimeframeLevel?)] = [("All", nil), ("Life", .life), ("Year", .year), ("Qtr", .quarter), ("Month", .month), ("Week", .week), ("Day", .day)]
        let buttons = ForEach(Array(items.enumerated()), id: \.offset) { _, item in pill(item.0, level: item.1, rows: rows, proxy: proxy) }
        return Group {
            if narrow {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 8, alignment: .leading)], alignment: .leading, spacing: 8) { buttons }
            } else {
                ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 8) { buttons } }
            }
        }.accessibilityIdentifier("goals-pills")
    }

    private func pill(_ title: String, level: TimeframeLevel?, rows: [GoalTreeRow], proxy: ScrollViewProxy) -> some View {
        let selected = router.goalsTimeframe == level
        let spoken = level.map(GoalTreeOutline.levelName) ?? "All"
        return Button {
            router.goalsTimeframe = level
            if let index = GoalTreeOutline.jumpIndex(for: level, in: rows) {
                let id = rows[index].goal.id.uuidString
                router.goalsTreeScrollAnchor = id
                proxy.scrollTo(id, anchor: .top)
            } else if let level {
                AccessibilityNotification.Announcement(GoalTreeOutline.missingLevelAnnouncement(for: level)).post()
            }
        } label: {
            pillLabel(title, selected: selected)
        }
        .accessibilityLabel(spoken).accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint(level == nil ? "Scrolls to the top of the goals." : "Scrolls to the first \(spoken) goal.")
        .accessibilityIdentifier("goals-pill-\(title)").todayMeasured("goals-pill-\(title)")
    }

    private func pillLabel(_ title: String, selected: Bool) -> some View {
        let ink: Color = selected ? Color.white : TodayInk.secondary
        let fill: Color = selected ? TodayInk.accent : TodayInk.quietFill
        return TodayCopy.text(title).font(.subheadline.weight(.semibold)).foregroundStyle(ink)
            .padding(.horizontal, 12).frame(minWidth: 44, minHeight: 44)
            .background(fill, in: Capsule())
    }

    private func tree(_ rows: [GoalTreeRow], narrow: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 { TodayInk.hairline.frame(height: 1) }
                GoalsTreeRow(row: row, catalog: session.catalog, selected: router.selectedGoalID == row.goal.id,
                             twoPanes: twoPanes, narrow: narrow, onSelect: { router.selectedGoalID = row.goal.id },
                             onStatus: { status in Task { await session.setStatus(row.goal, to: status, period: period) } })
            }
        }
        .padding(.horizontal, narrow ? 12 : 16).padding(.vertical, 8).todayCard()
        .accessibilityIdentifier("goals-tree-card").todayMeasured("goals-tree-card")
    }

    private var empty: some View {
        VStack(spacing: 8) {
            Text("No goals yet").font(.headline).foregroundStyle(TodayInk.primary)
            Text("Add a goal above to start your tree.").font(.subheadline).foregroundStyle(TodayInk.secondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 32)
        .accessibilityElement(children: .combine).accessibilityIdentifier("goals-empty")
    }
}
