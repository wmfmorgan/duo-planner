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
        Button(action: onSelect) {
            Group { if narrow { narrowBody } else { wideBody } }
                .padding(.leading, CGFloat(GoalTreeOutline.indent(depth: row.depth, narrow: narrow)))
                .padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
                .background(selected && twoPanes ? TodayInk.keepAllTint : Color.clear)
                .overlay(alignment: .leading) { if selected && twoPanes { TodayInk.accent.frame(width: 4) } }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .contain).accessibilityLabel(voiceLabel)
        .accessibilityValue("level \(row.depth + 1)")
        .accessibilityAction(named: "Mark To Do") { onStatus(.toDo) }
        .accessibilityAction(named: "Mark Doing") { onStatus(.doing) }
        .accessibilityAction(named: "Mark Done") { onStatus(.done) }
        .accessibilityAction(named: "Mark Cancelled") { onStatus(.cancelled) }
        .accessibilityIdentifier("goals-tree-row-\(row.goal.id.uuidString)")
        .todayMeasured("goals-tree-row-\(row.goal.id.uuidString)").id(row.goal.id.uuidString)
    }

    private var wideBody: some View {
        HStack(alignment: .top, spacing: 8) {
            circle
            HStack(alignment: .firstTextBaseline, spacing: 8) { levelChip; title; Spacer(minLength: 8); rollup }
        }
    }

    private var narrowBody: some View {
        VStack(alignment: .leading, spacing: 6) {
            title
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 8) { circle; levelChip; rollup }
                VStack(alignment: .leading, spacing: 4) { HStack { circle; rollup }; levelChip }
            }
        }
    }

    private var circle: some View {
        GoalStatusCircle(status: row.goal.status, identifier: "goals-status-\(row.goal.id.uuidString)",
                         onPrimary: { onStatus(row.goal.status == .done || row.goal.status == .cancelled ? .toDo : .done) },
                         onSelect: onStatus)
    }

    private var levelChip: some View {
        TodayCopy.text(GoalTreeOutline.levelLabel(for: row)).font(.caption.weight(.semibold)).foregroundStyle(TodayInk.secondary)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(TodayInk.quietFill, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
    }

    private var title: some View {
        Text(row.goal.title).font(.body.weight(.medium))
            .foregroundStyle(row.goal.status == .cancelled ? TodayInk.tertiary : TodayInk.primary)
            .strikethrough(row.goal.status == .cancelled).fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var rollup: some View {
        let active = GoalCascade.descendants(of: row.goal.id, in: catalog).filter { $0.status != .cancelled }
        let progress = GoalCascade.progress(for: row.goal.id, in: catalog)
        let percent = Int((progress * 100).rounded())
        if !active.isEmpty {
            HStack(spacing: 6) {
                Capsule().fill(TodayInk.hairline).frame(width: 36, height: 6).overlay(alignment: .leading) {
                    Capsule().fill(progress >= 1 ? TodayInk.complete : TodayInk.accent)
                        .frame(width: 36 * min(1, max(0, progress)), height: 6)
                }
                Text("\(percent)%").font(.footnote).monospacedDigit().foregroundStyle(TodayInk.secondary)
            }
        } else if row.goal.status == .done {
            Text("Done").font(.footnote).foregroundStyle(TodayInk.complete)
        } else {
            Text("\(percent)%").font(.footnote).monospacedDigit().foregroundStyle(TodayInk.secondary)
        }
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
