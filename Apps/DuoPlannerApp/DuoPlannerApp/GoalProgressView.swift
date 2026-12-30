import SwiftUI
struct GoalProgressView: View {
    var progress: Double
    var caption: String
    var compact: Bool
    var progressID: String? = nil
    var percentID: String? = nil
    var body: some View {
        Group { if compact { pair(6) } else { flexible } }.fixedSize(horizontal: compact, vertical: false)
    }
    private var flexible: some View {
        ViewThatFits(in: .horizontal) { pair(8); VStack(alignment: .leading, spacing: 4) { bar; label } }
    }
    private func pair(_ spacing: CGFloat) -> some View { HStack(spacing: spacing) { bar; label } }
    private var label: some View {
        let text = Text(caption).font(.footnote).monospacedDigit().foregroundStyle(TodayInk.secondary).lineLimit(1).fixedSize(horizontal: true, vertical: false)
        return Group { if let percentID { text.accessibilityIdentifier(percentID).todayMeasured(percentID) } else { text } }
    }
    @ViewBuilder private var bar: some View { if compact { compactBar } else { flexibleBar } }
    private var compactBar: some View {
        Capsule().fill(TodayInk.hairline).frame(width: 36, height: 6).overlay(alignment: .leading) {
            Capsule().fill(progress >= 1 ? TodayInk.complete : TodayInk.accent).frame(width: 36 * CGFloat(min(1, max(0, progress))), height: 6)
        }
    }
    private var flexibleBar: some View {
        let clamped = min(1, max(0, progress))
        let drawn = GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(TodayInk.hairline)
                Capsule().fill(clamped >= 1 ? TodayInk.complete : TodayInk.accent).frame(width: proxy.size.width * clamped)
            }
        }.frame(minWidth: 36, maxWidth: .infinity).frame(height: 6)
        return Group { if let progressID { drawn.accessibilityIdentifier(progressID).todayMeasured(progressID) } else { drawn } }
    }
}
