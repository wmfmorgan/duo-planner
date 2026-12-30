import SwiftUI

struct GoalProgressView: View {
    var progress: Double
    var caption: String
    var minWidth: CGFloat = 36
    var maxWidth: CGFloat = 36

    var body: some View {
        HStack(spacing: 6) {
            bar
            Text(caption).font(.footnote).monospacedDigit().foregroundStyle(TodayInk.secondary)
                .lineLimit(1).fixedSize(horizontal: true, vertical: false)
        }.fixedSize(horizontal: true, vertical: false)
    }

    private var bar: some View {
        let clamped = min(1, max(0, progress))
        return GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(TodayInk.hairline)
                Capsule().fill(clamped >= 1 ? TodayInk.complete : TodayInk.accent).frame(width: proxy.size.width * clamped)
            }
        }.frame(minWidth: minWidth, maxWidth: maxWidth).frame(height: 6)
    }
}
