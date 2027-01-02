import SwiftUI
import DuoPlannerCore

struct GoalInspectorView: View {
    @Bindable var router: PlannerRouter
    var session: SpreadSession
    var period: PeriodKey
    var goalID: UUID
    @Environment(\.displayPosture) private var posture
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    static let statusSegmentHorizontalPadding: CGFloat = 8

    var body: some View {
        let inset: CGFloat = (posture.isNarrowTwoPane || posture == .folded) ? 20 : 24
        Group {
            if let goal = session.goal(id: goalID) { inspector(goal, inset: inset) }
            else { GoalsSelectGoalPlaceholder() }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func inspector(_ goal: Goal, inset: CGFloat) -> some View {
        let crumbs = GoalTreeOutline.ancestorCrumbs(for: goal, in: session.catalog)
        return VStack(alignment: .leading, spacing: 0) {
            if posture != .folded { inspectorHeader(goal) }
            if !crumbs.isEmpty { ancestorStrip(crumbs) }
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    titleCard(goal)
                    rollupCard(goal)
                    childrenCard(goal)
                }.padding(.horizontal, inset).padding(.top, 16).padding(.bottom, 60).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(TabPlaceholderView.canvas)
        .toolbar {
            if posture == .folded {
                ToolbarItem(placement: .topBarTrailing) { editButton(goal) }
            }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("goals-inspector").todayMeasured("goals-inspector")
    }

    private func inspectorHeader(_ goal: Goal) -> some View {
        HStack {
            Spacer()
            editButton(goal)
        }.padding(.horizontal, 8).frame(minHeight: 44)
    }

    private func editButton(_ goal: Goal) -> some View {
        Button("Edit") {
            session.lastErrorMessage = nil
            router.openGoalEditor(for: goal, onePane: posture == .folded)
        }
            .buttonStyle(.plain)
            .foregroundStyle(TodayInk.accent)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
            .accessibilityLabel("Edit").accessibilityHint("Edits the title, level, period and parent.")
            .accessibilityIdentifier("goals-inspector-edit").todayMeasured("goals-inspector-edit")
    }

    private func ancestorStrip(_ crumbs: [(id: UUID, label: String)]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(Array(crumbs.enumerated()), id: \.element.id) { index, crumb in
                    if index > 0 { Text("›").foregroundStyle(TodayInk.tertiary) }
                    Button(crumb.label) { router.selectGoal(id: crumb.id) }
                        .font(.footnote).foregroundStyle(TodayInk.accent).frame(minHeight: 44)
                        .accessibilityIdentifier("goals-ancestor-\(crumb.id.uuidString)")
                }
            }.padding(.horizontal, 16)
        }
        .frame(maxWidth: .infinity).frame(minHeight: 44).background(TodayInk.quietFill)
        .accessibilityElement(children: .contain).accessibilityLabel("Ancestor path")
        .accessibilityIdentifier("goals-ancestor-strip")
    }

    private func titleCard(_ goal: Goal) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(goal.title).font(.title2.weight(.semibold))
                .foregroundStyle(goal.status == .cancelled ? TodayInk.tertiary : TodayInk.primary)
                .strikethrough(goal.status == .cancelled).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("goals-inspector-title").todayMeasured("goals-inspector-title")
            Text("\(GoalTreeOutline.levelName(goal.level)) · \(GoalTreeOutline.periodLabel(goal.periodKey))")
                .font(.subheadline).foregroundStyle(TodayInk.secondary).fixedSize(horizontal: false, vertical: true)
            statusControl(goal)
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).todayCard()
    }

    private func statusControl(_ goal: Goal) -> some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize { VStack(spacing: 8) { statusButtons(goal, stacked: true) } }
            else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 4) { statusButtons(goal, stacked: false) }
                    VStack(spacing: 8) { statusButtons(goal, stacked: true) }
                }
            }
        }
        .accessibilityElement(children: .contain).accessibilityLabel("Status").accessibilityIdentifier("goals-inspector-status")
    }

    @ViewBuilder private func statusButtons(_ goal: Goal, stacked: Bool) -> some View {
        ForEach(GoalStatus.allCases, id: \.self) { status in
            let selected = goal.status == status
            Button { Task { await session.setStatus(goal, to: status, period: period) } } label: {
                TodayCopy.text(GoalTreeOutline.statusName(status)).font(.subheadline.weight(.semibold))
                    .foregroundStyle(selected ? Color.white : TodayInk.primary).lineLimit(stacked ? nil : 1)
                    .fixedSize(horizontal: !stacked, vertical: false)
                    .padding(.horizontal, Self.statusSegmentHorizontalPadding)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(selected ? TodayInk.accent : TodayInk.quietFill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
                .accessibilityLabel(GoalTreeOutline.statusName(status))
                .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
                .accessibilityIdentifier("goals-inspector-status-\(status.rawValue)")
                .todayMeasured("goals-inspector-status-\(status.rawValue)")
        }
    }

    private func rollupCard(_ goal: Goal) -> some View {
        let snap = GoalTreeOutline.rollup(for: goal, in: session.catalog)
        let cancelled = GoalTreeOutline.cancelledDescendantCount(for: goal, in: session.catalog)
        return VStack(alignment: .leading, spacing: 8) {
            Text("LIVE RECURSIVE ROLLUP").font(.caption.weight(.semibold)).tracking(0.7).foregroundStyle(TodayInk.secondary)
            if snap.hasActiveDescendants {
                GoalProgressView(progress: snap.progress, caption: "\(snap.percent)%")
                Text(GoalTreeOutline.rollupLine(snap: snap, cancelled: cancelled))
                    .font(.footnote).foregroundStyle(TodayInk.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("goals-inspector-rollup")
            } else {
                Text(GoalTreeOutline.statusName(goal.status)).font(.body).foregroundStyle(TodayInk.primary)
                    .accessibilityIdentifier("goals-inspector-rollup")
            }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).todayCard()
    }

    private func childrenCard(_ goal: Goal) -> some View {
        let kids = GoalCascade.children(of: goal.id, in: session.catalog)
        return VStack(alignment: .leading, spacing: 8) {
            Text("CHILD GOALS (\(kids.count))").font(.caption.weight(.semibold)).tracking(0.7).foregroundStyle(TodayInk.secondary)
            if kids.isEmpty { Text("No child goals.").font(.subheadline).foregroundStyle(TodayInk.secondary) }
            else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(kids.enumerated()), id: \.element.id) { index, child in
                        if index > 0 { TodayInk.hairline.frame(height: 1) }
                        childRow(child)
                    }
                }
            }
            TodayInk.hairline.frame(height: 1)
            GoalsAddField(
                prompt: "Add child goal…",
                identifier: "goals-add-child",
                addLabel: "Add child goal",
                narrow: posture.isNarrowTwoPane
            ) { title in
                let targetPeriod = GoalEditing.childDefaults(under: goal, today: period).period
                let created = await session.addTreeGoal(
                    title: title, periodKey: targetPeriod, parentID: goal.id, refreshPeriod: period
                )
                guard let created else { return false }
                GoalsAddField.handleCreatedGoal(created, in: router, selectInInspector: false)
                return true
            }.id(goal.id)
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).todayCard()
    }

    private func childRow(_ child: Goal) -> some View {
        let snap = GoalTreeOutline.rollup(for: child, in: session.catalog)
        let narrow = posture.isNarrowTwoPane
        let layout = narrow
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
        return layout {
            if narrow {
                childTitleButton(child, snap: snap, includeRollup: false)
                childMeta(child, snap: snap)
            } else {
                childStatusCircle(child)
                childTitleButton(child, snap: snap, includeRollup: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("goals-child-row-\(child.id.uuidString)")
        .todayMeasured("goals-child-row-\(child.id.uuidString)")
    }

    private func childTitleButton(_ child: Goal, snap: GoalRollup, includeRollup: Bool) -> some View {
        Button { router.selectGoal(id: child.id) } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                childTitle(child)
                if includeRollup { childRollup(child, snap: snap) }
            }
        }
        .buttonStyle(.plain)
    }

    private func childMeta(_ child: Goal, snap: GoalRollup) -> some View {
        HStack(alignment: .center, spacing: 8) {
            childStatusCircle(child)
            childRollup(child, snap: snap)
        }
        .fixedSize()
    }

    private func childTitle(_ child: Goal) -> some View {
        Text(child.title).font(.body.weight(.medium))
            .foregroundStyle(child.status == .cancelled ? TodayInk.tertiary : TodayInk.primary)
            .strikethrough(child.status == .cancelled)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func childStatusCircle(_ child: Goal) -> some View {
        GoalStatusCircle(status: child.status, identifier: "goals-child-status-\(child.id.uuidString)",
            onSelect: { status in Task { await session.setStatus(child, to: status, period: period) } })
    }

    @ViewBuilder private func childRollup(_ child: Goal, snap: GoalRollup) -> some View {
        if snap.hasActiveDescendants { GoalProgressView(progress: snap.progress, caption: "\(snap.percent)%") }
        else if child.status == .done { Text("Done").font(.footnote).foregroundStyle(TodayInk.complete) }
        else { Text("\(snap.percent)%").font(.footnote).monospacedDigit().foregroundStyle(TodayInk.secondary) }
    }
}

struct GoalsSelectGoalPlaceholder: View {
    var body: some View {
        Text("Select a goal").font(.headline).foregroundStyle(TodayInk.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityIdentifier("goals-select-placeholder").todayMeasured("goals-select-placeholder")
    }
}

struct GoalsSessionPlaceholder: View {
    var body: some View {
        VStack(spacing: 12) { ProgressView(); Text("Loading goals…").font(.headline).foregroundStyle(TodayInk.secondary) }
            .padding(24).frame(maxWidth: .infinity, maxHeight: .infinity).background(TabPlaceholderView.canvas)
            .accessibilityElement(children: .combine).accessibilityIdentifier("goals-session-loading").todayMeasured("goals-session-loading")
    }
}
