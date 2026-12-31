import SwiftUI

struct GoalProgressView: View {
    static let minimumBarWidth: CGFloat = 32
    var progress: Double
    var caption: String
    var maxWidth: CGFloat = 36

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                bar.frame(minWidth: Self.minimumBarWidth, maxWidth: maxWidth).layoutPriority(0)
                    .accessibilityIdentifier("goals-progress-bar").todayMeasured("goals-progress-bar")
                percent.layoutPriority(1)
            }
            percent
        }
    }

    private var percent: some View {
        Text(caption).font(.footnote).monospacedDigit().foregroundStyle(TodayInk.secondary).lineLimit(1)
    }

    private var bar: some View {
        let clamped = min(1, max(0, progress))
        return GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(TodayInk.hairline)
                Capsule().fill(clamped >= 1 ? TodayInk.complete : TodayInk.accent).frame(width: proxy.size.width * clamped)
            }
        }.frame(height: 6)
    }
}
