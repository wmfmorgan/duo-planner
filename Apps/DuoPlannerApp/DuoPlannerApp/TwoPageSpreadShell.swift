import SwiftUI
import DuoPlannerCore

struct TwoPageSpreadShell<Left: View, Right: View>: View {
    @Environment(\.displayPosture) private var posture
    var leftRatio: CGFloat = 0.5
    @ViewBuilder var left: () -> Left
    @ViewBuilder var right: () -> Right

    var body: some View {
        switch posture {
        case .folded:
            TabView {
                left().tag(0)
                right().tag(1)
            }
            .tabViewStyle(.page(indexDisplayMode: .automatic))
        case .unfolded(let hingeGap, let leftWidth, let rightWidth):
            let widths = split(leftWidth: leftWidth, rightWidth: rightWidth)
            HStack(spacing: hingeGap) {
                left().frame(width: widths.left)
                right().frame(width: widths.right)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func split(leftWidth: CGFloat, rightWidth: CGFloat) -> (left: CGFloat, right: CGFloat) {
        let usable = leftWidth + rightWidth
        let ratio = min(max(leftRatio, 0.2), 0.8)
        let left = max((usable * ratio).rounded(.down), 1)
        return (left, max(usable - left, 1))
    }
}

extension TimeframeLevel {
    var spreadLeftRatio: CGFloat {
        switch self {
        case .life, .year: 0.42
        case .quarter, .month: 0.5
        case .week, .day: 0.38
        }
    }
}
