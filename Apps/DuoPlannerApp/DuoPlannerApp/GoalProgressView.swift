import SwiftUI

struct GoalProgressView: View {
    var progress: Double
    var caption: String
    var maxWidth: CGFloat = 36

    var body: some View {
        HStack(spacing: 6) {
            bar.layoutPriority(0)
            Text(caption).font(.footnote).monospacedDigit().foregroundStyle(TodayInk.secondary)
                .lineLimit(1).fixedSize(horizontal: true, vertical: false).layoutPriority(1)
        }
    }

    private var bar: some View {
        let clamped = min(1, max(0, progress))
        return GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(TodayInk.hairline)
                Capsule().fill(clamped >= 1 ? TodayInk.complete : TodayInk.accent).frame(width: proxy.size.width * clamped)
            }
        }.frame(minWidth: 0, maxWidth: maxWidth).frame(height: 6)
    }
}
