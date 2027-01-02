import SwiftUI
import DuoPlannerCore

struct GoalEditorView: View {
    @Bindable var router: PlannerRouter
    var session: SpreadSession
    var period: PeriodKey
    var goalID: UUID
    var showsInlineHeader: Bool
    @Environment(\.displayPosture) private var posture
    @State private var isSaving = false

    var body: some View {
        let inset: CGFloat = (posture.isNarrowTwoPane || posture == .folded) ? 20 : 24
        Group {
            if original == nil {
                GoalsSelectGoalPlaceholder()
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    if showsInlineHeader { header(narrow: posture.isNarrowTwoPane) }
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            if let message = session.lastErrorMessage {
                                Text(message).font(.footnote).foregroundStyle(TodayInk.destructive)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityIdentifier("goals-editor-error")
                            }
                            titleField
                            levelSection
                            periodSection
                            parentSection
                        }
                        .padding(.horizontal, inset).padding(.top, 16).padding(.bottom, 60)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .background(TabPlaceholderView.canvas)
        .navigationTitle("Edit Goal").navigationBarTitleDisplayMode(.inline)
        .toolbar { if original != nil, !showsInlineHeader { editorToolbar } }
        .accessibilityElement(children: .contain).accessibilityIdentifier("goals-editor").todayMeasured("goals-editor")
    }

    @ToolbarContentBuilder private var editorToolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) { cancelButton }
        ToolbarItem(placement: .confirmationAction) { saveButton }
    }

    private func header(narrow: Bool) -> some View {
        VStack(spacing: 0) {
            HStack {
                cancelButton
                Spacer()
                if !narrow { Text("Edit Goal").font(.headline.weight(.semibold)).foregroundStyle(TodayInk.primary) }
                Spacer()
                saveButton
            }.padding(.horizontal, 8)
            if narrow {
                Text("Edit Goal").font(.headline.weight(.semibold)).foregroundStyle(TodayInk.primary)
                    .frame(maxWidth: .infinity).padding(.bottom, 8)
            }
        }.frame(minHeight: 44)
    }

    private var cancelButton: some View {
        Button("Cancel") { router.closeGoalEditor() }
            .buttonStyle(.plain)
            .foregroundStyle(TodayInk.accent)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
            .accessibilityLabel("Cancel").accessibilityIdentifier("goals-editor-cancel").todayMeasured("goals-editor-cancel")
    }

    private var saveButton: some View {
        Button("Save") { Task { await save() } }
            .buttonStyle(.plain)
            .fontWeight(.semibold)
            .foregroundStyle(TodayInk.accent)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
            .disabled(!canSave || isSaving)
            .accessibilityLabel("Save").accessibilityIdentifier("goals-editor-save").todayMeasured("goals-editor-save")
    }

    private var titleField: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("TITLE")
            TextField("Title", text: titleBinding).frame(minHeight: 44)
                .accessibilityLabel("Title").accessibilityIdentifier("goals-editor-title").todayMeasured("goals-editor-title")
        }.padding(16).todayCard()
    }

    private var levelSection: some View {
        let parent = parentGoal
        return VStack(alignment: .leading, spacing: 8) {
            sectionLabel("LEVEL")
            FlowLevelPills(level: draft.level, parent: parent, onSelect: applyLevel)
            if let note = GoalEditing.levelRestrictionNote(for: parent) {
                footnote(note)
            }
            if let note = GoalEditing.incompatibleChildrenNote(level: draft.level, count: incompatibleCount) { footnote(note) }
        }.padding(16).todayCard()
    }

    private var periodSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("PERIOD")
            periodControl
            if draft.level == .day, parentGoal?.level == .day, parentGoal?.periodKey == draft.period {
                footnote("Same day as its parent.")
            }
            if draft.level == .day, draft.period != original?.periodKey, let note = GoalEditing.sameDayMoveNote(count: sameDayCount) {
                footnote(note)
            }
            if let moved = draft.periodMoved { footnote(GoalEditing.periodMovedNote(moved)) }
        }.padding(16).todayCard()
    }

    @ViewBuilder private var periodControl: some View {
        switch draft.level {
        case .life:
            Text("Life goals have no period.").font(.body).foregroundStyle(TodayInk.secondary)
        case .day:
            if parentGoal?.level == .day, parentGoal?.periodKey == draft.period {
                Text(GoalTreeOutline.periodLabel(draft.period)).font(.body).foregroundStyle(TodayInk.primary)
            } else {
                DatePicker("Day", selection: dayBinding, in: dayRange, displayedComponents: .date)
                    .datePickerStyle(.graphical).labelsHidden().accessibilityIdentifier("goals-editor-day")
            }
        default:
            periodStepper
        }
    }

    private var periodStepper: some View {
        let parentPeriod = parentGoal?.periodKey
        let previous = GoalEditing.stepPeriod(draft.period, delta: -1, within: parentPeriod)
        let next = GoalEditing.stepPeriod(draft.period, delta: 1, within: parentPeriod)
        let name = GoalTreeOutline.levelName(draft.level)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button { if let previous { setPeriod(previous) } } label: {
                    Image(systemName: "chevron.left").frame(minWidth: 44, minHeight: 44)
                }.disabled(previous == nil).accessibilityLabel("Previous \(name)")
                Spacer()
                Text(GoalTreeOutline.periodLabel(draft.period)).font(.body.weight(.semibold)).accessibilityAddTraits(.isHeader)
                Spacer()
                Button { if let next { setPeriod(next) } } label: {
                    Image(systemName: "chevron.right").frame(minWidth: 44, minHeight: 44)
                }.disabled(next == nil).accessibilityLabel("Next \(name)")
            }
            if let span = GoalEditing.dateSpan(for: draft.period, timeZone: session.dayCalendar.timeZone) { footnote(span) }
        }
    }

    private var parentSection: some View {
        let parents = original.map {
            GoalEditing.validParents(for: $0, level: draft.level, period: draft.period, in: session.catalog)
        } ?? []
        return VStack(alignment: .leading, spacing: 8) {
            sectionLabel("PARENT")
            parentRow(title: "None (top level)", selected: draft.parentID == nil, label: "Parent, none, top level") {
                applyParent(nil)
            }
            ForEach(parents, id: \.id) { candidate in
                let name = GoalTreeOutline.levelName(candidate.level)
                parentRow(
                    title: "\(name) · \(candidate.title)",
                    selected: draft.parentID == candidate.id,
                    label: "Parent, \(name), \(candidate.title)"
                ) { applyParent(candidate) }
            }
            footnote(GoalEditing.parentListNote(level: draft.level, period: draft.period))
            if parents.isEmpty { footnote("No goal can be its parent. It can stay at the top level.") }
        }.padding(16).todayCard()
    }

    private func parentRow(title: String, selected: Bool, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).foregroundStyle(TodayInk.primary).multilineTextAlignment(.leading)
                Spacer()
                if selected { Image(systemName: "checkmark").foregroundStyle(TodayInk.accent) }
            }
            .frame(minHeight: 44).padding(.horizontal, 8)
            .background(selected ? TodayInk.keepAllTint : Color.clear)
        }
        .buttonStyle(.plain).accessibilityLabel(label)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text).font(.caption.weight(.semibold)).foregroundStyle(TodayInk.secondary)
    }

    private func footnote(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(TodayInk.secondary).fixedSize(horizontal: false, vertical: true)
    }

    private var original: Goal? { session.goal(id: goalID) }
    private var draft: GoalEditorDraft {
        if let existing = router.goalEditorDraft, existing.goalID == goalID { return existing }
        guard let original else { preconditionFailure("Edit Goal needs a live goal.") }
        return GoalEditorDraft(goal: original)
    }
    private var parentGoal: Goal? { draft.parentID.flatMap { session.goal(id: $0) } }
    private var canSave: Bool {
        guard original != nil else { return false }
        return !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && incompatibleCount == 0
    }
    private var incompatibleCount: Int {
        guard let original else { return 0 }
        return GoalEditing.incompatibleChildren(of: original, newLevel: draft.level, newPeriod: draft.period, in: session.catalog).count
    }
    private var sameDayCount: Int {
        guard let original else { return 0 }
        return GoalEditing.sameDaySubGoals(of: original, in: session.catalog).count
    }
    private var dayRange: ClosedRange<Date> {
        GoalEditing.dayRange(within: parentGoal?.periodKey, calendar: session.dayCalendar) ?? Date.distantPast...Date.distantFuture
    }
    private var titleBinding: Binding<String> {
        Binding(get: { draft.title }, set: { value in updateDraft { $0.title = value } })
    }
    private var dayBinding: Binding<Date> {
        Binding(get: { dayDate(draft.period) }, set: { setPeriod(PeriodKey.day(containing: $0, timeZone: session.dayCalendar.timeZone)) })
    }

    private func updateDraft(_ mutate: (inout GoalEditorDraft) -> Void) {
        var next = draft
        mutate(&next)
        router.goalEditorDraft = next
    }

    private func applyLevel(_ level: TimeframeLevel) {
        updateDraft { draft in
            draft.level = level
            draft.period = GoalEditing.retargetPeriod(from: draft.period, to: level, parent: parentGoal, today: period)
            draft.periodMoved = nil
        }
    }

    private func applyParent(_ parent: Goal?) {
        updateDraft { draft in
            draft.parentID = parent?.id
            let moved = GoalEditing.reparentPeriod(draft.period, into: parent)
            draft.period = moved.period
            if moved.moved {
                draft.periodMoved = moved.period
            } else {
                draft.periodMoved = nil
            }
        }
    }

    private func setPeriod(_ period: PeriodKey) {
        updateDraft { draft in
            draft.period = period
            draft.periodMoved = nil
        }
    }

    private func dayDate(_ key: PeriodKey) -> Date { key.dateInterval(calendar: session.dayCalendar)?.start ?? Date() }

    private func save() async {
        guard let original, canSave, !isSaving else { return }
        isSaving = true
        defer { isSaving = false }
        let batch = GoalEditing.editedGoals(
            original: original, title: draft.title, level: draft.level, period: draft.period,
            parentID: draft.parentID, in: session.catalog
        )
        guard await session.saveEditedGoals(batch, refreshPeriod: period) else { return }
        router.closeGoalEditor()
    }
}

private struct FlowLevelPills: View {
    var level: TimeframeLevel
    var parent: Goal?
    var onSelect: (TimeframeLevel) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(TimeframeLevel.allCases, id: \.self) { item in
                let allowed = GoalEditing.isLevelAllowed(item, parent: parent)
                let selected = item == level
                let name = GoalTreeOutline.levelName(item)
                Button { onSelect(item) } label: {
                    Text(name).font(.subheadline.weight(.semibold))
                        .foregroundStyle(levelTint(selected: selected, allowed: allowed))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(selected ? TodayInk.accent : TodayInk.quietFill, in: Capsule())
                }
                .disabled(!allowed)
                .accessibilityLabel(allowed ? "Level, \(name)" : "Level, \(name), unavailable")
                .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
                .accessibilityIdentifier("goals-editor-level-\(item.rawValue)")
                .todayMeasured("goals-editor-level-\(item.rawValue)")
            }
        }
    }

    private func levelTint(selected: Bool, allowed: Bool) -> Color {
        if selected { return Color.white }
        if allowed { return TodayInk.secondary }
        return TodayInk.tertiary
    }
}
