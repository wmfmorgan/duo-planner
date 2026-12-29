import SwiftUI
import UIKit
import DuoPlannerCore

struct TodayRolloverReviewSheet: View {
    var period: PeriodKey
    var session: SpreadSession
    @Bindable var router: PlannerRouter
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var ownChoices: [UUID: RolloverChoice] = [:]
    @State private var applying = false

    var body: some View {
        let pending = RolloverPlanner.pendingReview(in: session.catalog, today: period)
        let resolved = RolloverReviewResolver.resolvedChoices(pending: pending, ownChoices: ownChoices)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if pending.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Nothing to review")
                                .font(.headline)
                                .foregroundStyle(TodayInk.primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 12)
                            manualCheckCard
                        }
                        .padding(.horizontal, 20)
                    } else {
                        VStack(alignment: .leading, spacing: 12) {
                            headerCard(pending: pending)
                            sectionLabel(
                                title: "UNFINISHED PAST-DUE GOALS",
                                trailing: TodayRolloverCopy.itemCount(pending.count),
                                titleID: "today-rollover-unfinished-label",
                                trailingID: "today-rollover-unfinished-count"
                            )
                            ForEach(displayOrder(from: pending)) { goal in
                                goalCard(goal, pending: pending, resolved: resolved)
                            }
                            sectionLabel(
                                title: "ROLLOVER SUMMARY",
                                trailing: "Rollup Impact",
                                titleID: "today-rollover-summary",
                                trailingID: "today-rollover-summary-trailing"
                            )
                            summaryCard(pending: pending, resolved: resolved)
                            cancelledNote
                            manualCheckCard
                            Button(TodayRolloverCopy.applyTitle(pending.count)) {
                                apply(ownChoices)
                            }
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(TodayInk.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .accessibilityIdentifier("today-rollover-apply")
                            .todayMeasured("today-rollover-apply")
                            .disabled(applying)
                        }
                        .padding(.horizontal, 20)
                    }
                    if let message = session.lastErrorMessage {
                        Text(message)
                            .font(.caption)
                            .foregroundStyle(TodayInk.secondary)
                            .padding(.horizontal, 20)
                    }
                }
                .padding(.vertical, 16)
            }
            .background(TabPlaceholderView.canvas)
            .navigationTitle("Rollover Review")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !pending.isEmpty {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { router.dismissSheet() }
                            .foregroundStyle(TodayInk.accent)
                            .disabled(applying)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        if pending.isEmpty {
                            router.dismissSheet()
                        } else {
                            apply(ownChoices)
                        }
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(TodayInk.accent)
                    .disabled(applying)
                }
            }
        }
        .accessibilityIdentifier("today-rollover-sheet")
        .todayMeasured("today-rollover-sheet")
    }

    @ViewBuilder
    private func headerHead(pending: [Goal]) -> some View {
        let copy = VStack(alignment: .leading, spacing: 4) {
            Text(TodayRolloverCopy.unfinishedTitle(pending.count))
                .font(.body.weight(.semibold))
                .foregroundStyle(TodayInk.primary)
            Text("Auto-rolled to Today on day open · Manual rollover ready anytime")
                .font(.footnote)
                .foregroundStyle(TodayInk.secondary)
                .todayMeasured("today-rollover-header-subtitle")
        }
        let glyph = Image(systemName: "clock.arrow.circlepath")
            .foregroundStyle(TodayInk.secondary)
            .accessibilityHidden(true)
            .todayMeasured("today-rollover-header-glyph")
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                glyph
                copy
            }
        } else {
            HStack(alignment: .top, spacing: 8) {
                glyph
                copy
            }
        }
    }

    private func headerCard(pending: [Goal]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            headerHead(pending: pending)
            Button("Keep All Today") {
                let allKeep = Dictionary(uniqueKeysWithValues: pending.map { ($0.id, RolloverChoice.keepToday) })
                apply(allKeep)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(TodayInk.accent)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(TodayInk.keepAllTint, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityIdentifier("today-rollover-keep-all")
            .todayMeasured("today-rollover-keep-all")
            .disabled(applying)
        }
        .padding(16)
        .background(TodayInk.hairline.opacity(0.35), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder
    private func goalCard(_ goal: Goal, pending: [Goal], resolved: [UUID: RolloverChoice]) -> some View {
        let parent = goal.parentID.flatMap { id in pending.first { $0.id == id } }
        let card = VStack(alignment: .leading, spacing: 8) {
            meta(goal)
            Text(goal.title)
                .font(.body.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            if let parent {
                Label("Sub-goal of \(parent.title)", systemImage: "arrow.turn.down.right")
                    .font(.footnote)
                    .foregroundStyle(TodayInk.secondary)
            }
            choices(goal, pending: pending, resolved: resolved)
            if let parent {
                let note = switch (ownChoices[goal.id] != nil, resolved[parent.id] == .cancel) {
                case (true, _): "Your choice"
                case (false, true): "Not cancelled with its parent"
                case (false, false): "Following parent goal"
                }
                Text(note)
                    .font(.caption)
                    .foregroundStyle(TodayInk.secondary)
            }
        }
        .padding(16)
        .todayCard()
        .todayMeasured("today-rollover-goal-\(goal.id.uuidString)")
        if parent != nil {
            HStack(spacing: 0) {
                Color.clear.frame(width: 16)
                card
            }
        } else {
            card
        }
    }

    private func meta(_ goal: Goal) -> some View {
        ViewThatFits(in: .horizontal) {
            metaLayout(goal, stacked: false)
            metaLayout(goal, stacked: true)
        }
    }

    private func metaLayout(_ goal: Goal, stacked: Bool) -> some View {
        Group {
            if stacked {
                VStack(alignment: .leading, spacing: 4) {
                    if let from = goal.rolledOverFromPeriodKey, let fromCopy = TodayRolloverCopy.fromDay(from) {
                        Text(fromCopy).fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(spacing: 6) {
                        Image(systemName: TodayInk.symbol(goal.status))
                        Text(TodayInk.statusName(goal.status))
                    }
                    domainPill(goal)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: 6) {
                    if let from = goal.rolledOverFromPeriodKey, let fromCopy = TodayRolloverCopy.fromDay(from) {
                        Text(fromCopy)
                        Text("·")
                    }
                    Image(systemName: TodayInk.symbol(goal.status))
                    Text(TodayInk.statusName(goal.status))
                    Spacer(minLength: 8)
                    domainPill(goal)
                }
            }
        }
        .font(.caption)
        .foregroundStyle(TodayInk.secondary)
    }

    private func sectionLabel(
        title: String,
        trailing: String,
        titleID: String,
        trailingID: String
    ) -> some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .todayMeasured(titleID)
                        .accessibilityIdentifier(titleID)
                    Text(trailing)
                        .todayMeasured(trailingID)
                        .accessibilityIdentifier(trailingID)
                }
            } else {
                HStack {
                    Text(title)
                        .todayMeasured(titleID)
                        .accessibilityIdentifier(titleID)
                    Spacer()
                    Text(trailing)
                        .todayMeasured(trailingID)
                        .accessibilityIdentifier(trailingID)
                }
            }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(TodayInk.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func domainPill(_ goal: Goal) -> some View {
        if let domain = GoalCascade.resolvedDomain(of: goal.id, in: session.catalog) {
            let colors = TodayInk.domain(domain)
            Text(domain.rawValue.capitalized)
                .font(.caption.weight(.semibold))
                .foregroundStyle(colors.text)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(colors.fill, in: Capsule())
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("today-rollover-goal-domain-\(goal.id.uuidString)")
                .todayMeasured("today-rollover-goal-domain-\(goal.id.uuidString)")
        }
    }

    private func summaryCard(pending: [Goal], resolved: [UUID: RolloverChoice]) -> some View {
        let values = pending.map { resolved[$0.id] ?? .keepToday }
        let keeping = values.filter { $0 == .keepToday }.count
        let moving = values.filter { $0 == .tomorrow }.count
        let cancelling = values.filter { $0 == .cancel }.count
        return VStack(alignment: .leading, spacing: 0) {
            summaryRow(
                "Keeping for Today",
                count: keeping,
                dot: TodayInk.accent,
                labelID: "today-rollover-summary-keeping-label",
                countID: "today-rollover-summary-keeping-count"
            )
            TodayInk.hairline.frame(height: 1)
            summaryRow(
                "Moving to Tomorrow",
                count: moving,
                dot: TodayInk.primary,
                labelID: "today-rollover-summary-moving-label",
                countID: "today-rollover-summary-moving-count"
            )
            TodayInk.hairline.frame(height: 1)
            summaryRow(
                "Marking Cancelled",
                count: cancelling,
                dot: TodayInk.tertiary,
                labelID: "today-rollover-summary-cancelled-label",
                countID: "today-rollover-summary-cancelled-count"
            )
        }
        .padding(16)
        .todayCard()
        .background {
            Color.clear
                .accessibilityElement()
                .accessibilityIdentifier("today-rollover-summary-card")
        }
        .todayMeasured("today-rollover-summary-card")
    }

    private func summaryRow(
        _ title: String,
        count: Int,
        dot: Color,
        labelID: String,
        countID: String
    ) -> some View {
        let stacked = dynamicTypeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
        let dotID = labelID.replacingOccurrences(of: "-label", with: "-dot")
        return layout {
            HStack(alignment: stacked ? .firstTextBaseline : .center, spacing: 8) {
                Circle()
                    .fill(dot)
                    .frame(width: 8, height: 8)
                    .alignmentGuide(.firstTextBaseline) { dimensions in
                        let capHeight = UIFont.preferredFont(forTextStyle: .body).capHeight
                        return dimensions[VerticalAlignment.center] + capHeight / 2
                    }
                    .accessibilityIdentifier(dotID)
                    .todayMeasured(dotID)
                Text(title)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: stacked ? .infinity : nil, alignment: .leading)
                    .accessibilityIdentifier(labelID)
            }
            if !stacked {
                Spacer()
            }
            Text(TodayRolloverCopy.goalCount(count))
                .foregroundStyle(TodayInk.secondary)
                .padding(.leading, stacked ? 16 : 0)
                .accessibilityIdentifier(countID)
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var cancelledNote: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "leaf")
                .font(.body)
                .foregroundStyle(TodayInk.complete)
                .accessibilityHidden(true)
            Text(TodayRolloverCopy.cancelledNote)
                .font(.subheadline)
                .foregroundStyle(TodayInk.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var manualCheckCard: some View {
        Button { Task { await session.load(period: period) } } label: {
            HStack(spacing: 8) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.body)
                    .foregroundStyle(TodayInk.accent)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Run Manual Rollover Check")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(TodayInk.primary)
                    if let checked = session.lastRolloverCheckedAt {
                        Text(TodayRolloverCopy.lastChecked(checked))
                            .font(.footnote)
                            .foregroundStyle(TodayInk.secondary)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: 44)
            .padding(16)
        }
        .buttonStyle(.plain)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(TodayInk.hairline, lineWidth: 1)
        )
        .accessibilityIdentifier("today-rollover-manual-check")
        .todayMeasured("today-rollover-manual-check")
    }

    private func displayOrder(from pending: [Goal]) -> [Goal] {
        let ids = Set(pending.map(\.id))
        func kids(_ id: UUID?) -> [Goal] {
            pending.filter { goal in
                if let id {
                    return goal.parentID == id
                }
                guard let parentID = goal.parentID else { return true }
                return !ids.contains(parentID)
            }
            .sorted(by: GoalCascade.ordered)
        }
        func walk(_ goal: Goal) -> [Goal] { [goal] + kids(goal.id).flatMap(walk) }
        return kids(nil).flatMap(walk)
    }

    private func tap(_ goal: Goal, _ choice: RolloverChoice, pending: [Goal]) {
        let before = RolloverReviewResolver.resolvedChoices(pending: pending, ownChoices: ownChoices)
        ownChoices[goal.id] = choice
        let after = RolloverReviewResolver.resolvedChoices(pending: pending, ownChoices: ownChoices)
        let count = pending.filter { sub in
            ownChoices[sub.id] == nil
                && sub.id != goal.id
                && GoalCascade.ancestors(of: sub.id, in: pending).contains { $0.id == goal.id }
                && before[sub.id] != after[sub.id]
        }.count
        if let text = TodayRolloverCopy.followAnnouncement(choice: choice, count: count) {
            AccessibilityNotification.Announcement(text).post()
        }
    }

    private func choices(
        _ goal: Goal,
        pending: [Goal],
        resolved: [UUID: RolloverChoice]
    ) -> some View {
        let options = [RolloverChoice.keepToday, .tomorrow, .cancel]
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) {
                ForEach(options, id: \.self) { choice in
                    rolloverChoiceButton(goal, choice, pending: pending, resolved: resolved)
                }
            }
            VStack(spacing: 8) {
                ForEach(options, id: \.self) { choice in
                    rolloverChoiceButton(goal, choice, pending: pending, resolved: resolved)
                }
            }
        }
    }

    private func rolloverChoiceButton(
        _ goal: Goal,
        _ choice: RolloverChoice,
        pending: [Goal],
        resolved: [UUID: RolloverChoice]
    ) -> some View {
        let selected = resolved[goal.id] ?? .keepToday
        let isSelected = selected == choice
        let title = switch choice {
        case .keepToday: "Keep Today"
        case .tomorrow: "Tomorrow"
        case .cancel: "Cancel Goal"
        }
        return Button { tap(goal, choice, pending: pending) } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isSelected ? Color.white : TodayInk.primary)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(isSelected ? TodayInk.accent : Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(isSelected ? Color.clear : TodayInk.hairline, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .todayMeasured("today-rollover-choice-\(choice.rawValue)")
        .disabled(applying)
    }

    private func apply(_ choices: [UUID: RolloverChoice]) {
        guard !applying else { return }
        applying = true
        Task {
            defer { applying = false }
            if await session.applyReview(choices, period: period) {
                router.dismissSheet()
            }
        }
    }

}
