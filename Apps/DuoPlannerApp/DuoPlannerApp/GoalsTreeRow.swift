import SwiftUI
import DuoPlannerCore

struct GoalsTreeRow: View {
    var row: GoalTreeRow
    var catalog: [Goal]
    var selected: Bool
    var twoPanes: Bool
    var narrow: Bool
    var onSelect: () -> Void
    var onStatus: (GoalStatus) -> Void

    var body: some View {
        rowChrome
            .accessibilityElement(children: .contain).accessibilityLabel(voiceLabel)
            .accessibilityValue("level \(row.depth + 1)")
            .accessibilityAction(named: "Mark To Do") { onStatus(.toDo) }
            .accessibilityAction(named: "Mark Doing") { onStatus(.doing) }
            .accessibilityAction(named: "Mark Done") { onStatus(.done) }
            .accessibilityAction(named: "Mark Cancelled") { onStatus(.cancelled) }
    }

    private var rowID: String { "goals-tree-row-\(row.goal.id.uuidString)" }
    private var indent: CGFloat { CGFloat(GoalTreeOutline.indent(depth: row.depth, narrow: narrow)) }
    private var showsSelection: Bool { selected && twoPanes }
    private var selectionFill: Color { showsSelection ? TodayInk.keepAllTint : Color.clear }

    private var rowChrome: some View {
        HStack(alignment: .top, spacing: 0) {
            Color.clear.frame(width: indent)
            Group { if narrow { narrowBody } else { wideBody } }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier(rowID).todayMeasured(rowID).id(rowID)
        }
        .padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
        .background(selectionFill)
        .overlay(alignment: .leading) { selectionBar }
    }

    private var selectionBar: some View {
        Group { if showsSelection { TodayInk.accent.frame(width: 4) } }
    }

    private var wideBody: some View {
        HStack(alignment: .top, spacing: 8) {
            circle
            HStack(alignment: .firstTextBaseline, spacing: 8) { levelChip; title; Spacer(minLength: 8); rollup }
                .contentShape(Rectangle()).onTapGesture(perform: onSelect)
        }
    }

    private var narrowBody: some View {
        VStack(alignment: .leading, spacing: 6) {
            title.contentShape(Rectangle()).onTapGesture(perform: onSelect)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 8) { circle; levelChip; rollup }
                VStack(alignment: .leading, spacing: 4) { HStack { circle; rollup }; levelChip }
            }
        }
    }

    private var circle: some View {
        GoalStatusCircle(status: row.goal.status, identifier: "goals-status-\(row.goal.id.uuidString)",
                         onPrimary: toggleStatus, onSelect: onStatus)
    }

    private func toggleStatus() {
        let next: GoalStatus = (row.goal.status == .done || row.goal.status == .cancelled) ? .toDo : .done
        onStatus(next)
    }

    private var levelChip: some View {
        TodayCopy.text(GoalTreeOutline.levelLabel(for: row)).font(.caption.weight(.semibold)).foregroundStyle(TodayInk.secondary)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(TodayInk.quietFill, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
    }

    private var title: some View {
        Text(row.goal.title).font(.body.weight(.medium)).foregroundStyle(titleInk)
            .strikethrough(row.goal.status == .cancelled).fixedSize(horizontal: false, vertical: true)
    }

    private var titleInk: Color { row.goal.status == .cancelled ? TodayInk.tertiary : TodayInk.primary }

    @ViewBuilder private var rollup: some View {
        let active = GoalCascade.descendants(of: row.goal.id, in: catalog).filter { $0.status != .cancelled }
        let progress = GoalCascade.progress(for: row.goal.id, in: catalog)
        let percent = Int((progress * 100).rounded())
        if !active.isEmpty {
            HStack(spacing: 6) { progressBar(progress); percentLabel(percent) }
        } else if row.goal.status == .done {
            Text("Done").font(.footnote).foregroundStyle(TodayInk.complete)
        } else {
            percentLabel(percent)
        }
    }

    private func percentLabel(_ percent: Int) -> some View {
        Text("\(percent)%").font(.footnote).monospacedDigit().foregroundStyle(TodayInk.secondary)
    }

    private func progressBar(_ progress: Double) -> some View {
        let fillWidth: CGFloat = CGFloat(36) * CGFloat(min(1, max(0, progress)))
        let fill: Color = progress >= 1 ? TodayInk.complete : TodayInk.accent
        return Capsule().fill(TodayInk.hairline).frame(width: 36, height: 6)
            .overlay(alignment: .leading) { Capsule().fill(fill).frame(width: fillWidth, height: 6) }
    }

    private var voiceLabel: String {
        let kids = GoalCascade.descendants(of: row.goal.id, in: catalog).filter { $0.status != .cancelled }
        let done = kids.isEmpty ? (row.goal.status == .done ? 1 : 0) : kids.filter { $0.status == .done }.count
        let active = kids.isEmpty ? (row.goal.status == .cancelled ? 0 : 1) : kids.count
        let progress = Int((GoalCascade.progress(for: row.goal.id, in: catalog) * 100).rounded())
        let level = row.parentIsDay && row.goal.level == .day ? "Day sub-goal of a Day goal" : "\(GoalTreeOutline.levelName(row.goal.level)) goal"
        return "\(row.goal.title), \(level), status \(TodayInk.statusName(row.goal.status)), \(progress)% complete, \(done) of \(active) active steps done"
    }
}
