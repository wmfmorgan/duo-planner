import SwiftUI
import DuoPlannerCore

struct TwoPageSpreadShell<Left: View, Right: View>: View {
    @Environment(\.displayPosture) private var posture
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
            HStack(spacing: hingeGap) {
                left().frame(width: leftWidth)
                right().frame(width: rightWidth)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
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
