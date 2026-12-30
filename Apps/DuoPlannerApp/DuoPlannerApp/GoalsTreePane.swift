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
                .padding(.horizontal, (narrow || !twoPanes) ? 20 : 24).padding(.vertical, 16)
            }
            .onAppear { if let anchor = router.goalsTreeScrollAnchor { proxy.scrollTo(anchor, anchor: .top) } }
        }
        .background(TabPlaceholderView.canvas)
    }

    private func pills(rows: [GoalTreeRow], proxy: ScrollViewProxy, narrow: Bool) -> some View {
        let items: [(String, TimeframeLevel?)] = [("All", nil), ("Life", .life), ("Year", .year), ("Qtr", .quarter), ("Month", .month), ("Week", .week), ("Day", .day)]
        let buttons = ForEach(Array(items.enumerated()), id: \.offset) { _, item in pill(item.0, level: item.1, rows: rows, proxy: proxy) }
        return Group {
            if narrow { GoalsPillWrap { buttons } }
            else { ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 8) { buttons } } }
        }.accessibilityElement(children: .contain).accessibilityIdentifier("goals-pills")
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
        } label: { pillLabel(title, selected: selected) }
        .accessibilityLabel(spoken).accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint(level == nil ? "Scrolls to the top of the goals." : "Scrolls to the first \(spoken) goal.")
        .accessibilityIdentifier("goals-pill-\(title)").todayMeasured("goals-pill-\(title)")
    }

    private func pillLabel(_ title: String, selected: Bool) -> some View {
        let ink: Color = selected ? Color.white : TodayInk.secondary
        let fill: Color = selected ? TodayInk.accent : TodayInk.quietFill
        return TodayCopy.text(title).font(.subheadline.weight(.semibold)).foregroundStyle(ink)
            .fixedSize(horizontal: true, vertical: false)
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
        .accessibilityElement(children: .contain)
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

private struct GoalsPillWrap: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { wrap(proposal.width ?? 0, subviews, nil) }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) { _ = wrap(bounds.width, subviews, bounds) }
    private func wrap(_ width: CGFloat, _ subviews: Subviews, _ bounds: CGRect?) -> CGSize {
        var x = bounds?.minX ?? 0, y = bounds?.minY ?? 0, rowH: CGFloat = 0, start = x
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > start, x + size.width > start + width { x = start; y += rowH + 8; rowH = 0 }
            if bounds != nil { view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size)) }
            x += size.width + 8; rowH = max(rowH, size.height)
        }
        return CGSize(width: width, height: y - (bounds?.minY ?? 0) + rowH)
    }
}
