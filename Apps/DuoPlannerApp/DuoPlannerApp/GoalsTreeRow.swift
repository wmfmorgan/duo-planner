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
        let snap = GoalTreeOutline.rollup(for: row.goal, in: catalog)
        rowChrome(snap: snap).accessibilityElement(children: .contain).accessibilityLabel(voiceLabel(snap: snap))
            .accessibilityValue("level \(row.depth + 1)").accessibilityAddTraits(.isButton).accessibilityAction { onSelect() }
            .accessibilityIdentifier(rowID).id(row.goal.id.uuidString)
    }

    static let selectionBarGap: CGFloat = 12
    static let narrowCardInset: CGFloat = 12
    private static let selectionBarWidth: CGFloat = 4
    static func cardInset(narrow: Bool) -> CGFloat { narrow ? narrowCardInset : selectionBarWidth + selectionBarGap }
    private var rowID: String { "goals-tree-row-\(row.goal.id.uuidString)" }
    private var indent: CGFloat { CGFloat(GoalTreeOutline.indent(depth: row.depth, narrow: narrow)) }
    private var showsSelection: Bool { selected && twoPanes }

    private func voiceLabel(snap: GoalRollup) -> String {
        let phrase = row.parentIsDay && row.goal.level == .day ? "Day sub-goal of a Day goal" : "\(GoalTreeOutline.levelName(row.goal.level)) goal"
        return GoalTreeOutline.voiceLabel(for: row.goal, snap: snap, levelPhrase: phrase)
    }

    private func rowChrome(snap: GoalRollup) -> some View {
        let inset = Self.cardInset(narrow: narrow)
        return HStack(alignment: .top, spacing: 0) {
            Color.clear.frame(width: Self.selectionBarWidth + indent)
            Group { if narrow { narrowBody(snap: snap) } else { wideBody(snap: snap) } }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, inset - Self.selectionBarWidth).todayMeasured(rowID)
        }
        .padding(.trailing, inset).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
        .background(showsSelection ? TodayInk.keepAllTint : Color.clear)
        .overlay(alignment: .leading) { if showsSelection { TodayInk.accent.frame(width: Self.selectionBarWidth) } }
        .contentShape(Rectangle()).onTapGesture(perform: onSelect)
        .padding(.horizontal, -inset) // The selection fill and bar reach the card's edges; content stays on the card inset.
    }

    private func wideBody(snap: GoalRollup) -> some View {
        HStack(alignment: .top, spacing: 8) {
            circle
            Button(action: onSelect) { HStack(alignment: .firstTextBaseline, spacing: 8) { levelChip; title; Spacer(minLength: 8); rollup(snap: snap) } }.buttonStyle(.plain)
        }
    }

    private func narrowBody(snap: GoalRollup) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: onSelect) { title.frame(maxWidth: .infinity, alignment: .leading) }.buttonStyle(.plain)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 8) { circle; levelChip; rollup(snap: snap) }
                VStack(alignment: .leading, spacing: 4) { HStack { circle; rollup(snap: snap) }; levelChip }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private var circle: some View {
        GoalStatusCircle(status: row.goal.status, identifier: "goals-status-\(row.goal.id.uuidString)", onSelect: onStatus)
    }

    private var levelChip: some View {
        TodayCopy.text(GoalTreeOutline.levelLabel(for: row)).font(.caption.weight(.semibold)).foregroundStyle(TodayInk.secondary)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(TodayInk.quietFill, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
    }

    private var title: some View {
        Text(row.goal.title).font(.body.weight(.medium)).foregroundStyle(row.goal.status == .cancelled ? TodayInk.tertiary : TodayInk.primary)
            .strikethrough(row.goal.status == .cancelled).multilineTextAlignment(.leading)
            .lineLimit(nil).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func rollup(snap: GoalRollup) -> some View {
        Group {
            if snap.hasActiveDescendants { GoalProgressView(progress: snap.progress, caption: "\(snap.percent)%") }
            else if row.goal.status == .done { Text("Done").font(.footnote).foregroundStyle(TodayInk.complete) }
            else { Text("\(snap.percent)%").font(.footnote).monospacedDigit().foregroundStyle(TodayInk.secondary).lineLimit(1) }
        }
    }
}
