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
        rowChrome.accessibilityElement(children: .contain).accessibilityLabel(voiceLabel)
            .accessibilityValue("level \(row.depth + 1)").accessibilityAddTraits(.isButton).accessibilityAction { onSelect() }
            .accessibilityIdentifier(rowID).id(row.goal.id.uuidString)
    }
    private var rowID: String { "goals-tree-row-\(row.goal.id.uuidString)" }
    private var indent: CGFloat { CGFloat(GoalTreeOutline.indent(depth: row.depth, narrow: narrow)) }
    private var showsSelection: Bool { selected && twoPanes }
    private var snap: GoalRollup { GoalTreeOutline.rollup(for: row.goal, in: catalog) }
    private var voiceLabel: String {
        let phrase = row.parentIsDay && row.goal.level == .day ? "Day sub-goal of a Day goal" : "\(GoalTreeOutline.levelName(row.goal.level)) goal"
        return GoalTreeOutline.voiceLabel(for: row.goal, in: catalog, levelPhrase: phrase)
    }
    private var rowChrome: some View {
        HStack(alignment: .top, spacing: 0) {
            Color.clear.frame(width: indent)
            Group { if narrow { narrowBody } else { wideBody } }.frame(maxWidth: .infinity, alignment: .leading).todayMeasured(rowID)
        }
        .padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
        .background(showsSelection ? TodayInk.keepAllTint : Color.clear)
        .overlay(alignment: .leading) { if showsSelection { TodayInk.accent.frame(width: 4) } }
        .contentShape(Rectangle()).onTapGesture(perform: onSelect)
    }
    private var wideBody: some View {
        HStack(alignment: .top, spacing: 8) {
            circle
            Button(action: onSelect) { HStack(alignment: .firstTextBaseline, spacing: 8) { levelChip; title; Spacer(minLength: 8); rollup } }.buttonStyle(.plain)
        }
    }
    private var narrowBody: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: onSelect) { title.frame(maxWidth: .infinity, alignment: .leading) }.buttonStyle(.plain)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 8) { circle; levelChip; rollup }
                VStack(alignment: .leading, spacing: 4) { HStack { circle; rollup }; levelChip }
            }
        }
    }
    private var circle: some View {
        GoalStatusCircle(status: row.goal.status, identifier: "goals-status-\(row.goal.id.uuidString)", onPrimary: { onStatus((row.goal.status == .done || row.goal.status == .cancelled) ? .toDo : .done) }, onSelect: onStatus)
    }
    private var levelChip: some View {
        TodayCopy.text(GoalTreeOutline.levelLabel(for: row)).font(.caption.weight(.semibold)).foregroundStyle(TodayInk.secondary)
            .fixedSize(horizontal: true, vertical: false).padding(.horizontal, 6).padding(.vertical, 2)
            .background(TodayInk.quietFill, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
    }
    private var title: some View {
        Text(row.goal.title).font(.body.weight(.medium)).foregroundStyle(row.goal.status == .cancelled ? TodayInk.tertiary : TodayInk.primary)
            .strikethrough(row.goal.status == .cancelled).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
    }
    @ViewBuilder private var rollup: some View {
        Group {
            if snap.hasActiveDescendants { GoalProgressView(progress: snap.progress, caption: "\(snap.percent)%", compact: true) }
            else if row.goal.status == .done { Text("Done").font(.footnote).foregroundStyle(TodayInk.complete) }
            else { Text("\(snap.percent)%").font(.footnote).monospacedDigit().foregroundStyle(TodayInk.secondary).lineLimit(1) }
        }.fixedSize(horizontal: true, vertical: false)
    }
}
