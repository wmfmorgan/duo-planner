import SwiftUI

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
        case .unfolded(let layout):
            SpreadPaneLayout(layout: layout) {
                pane(left())
                    .accessibilityIdentifier("spread-first")
                SpreadGutter(axis: layout.axis)
                pane(right())
                    .accessibilityIdentifier("spread-second")
            }
        }
    }

    private func pane<Content: View>(_ content: Content) -> some View {
        ZStack(alignment: .topLeading) { content }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .clipped()
            .accessibilityElement(children: .contain)
    }
}

private struct SpreadPaneLayout: Layout {
    var layout: SpreadLayout

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 3 else { return }
        place(subviews[0], rect: layout.first, in: bounds)
        place(subviews[1], rect: layout.gutter, in: bounds)
        place(subviews[2], rect: layout.second, in: bounds)
    }

    private func place(_ subview: LayoutSubview, rect: CGRect, in bounds: CGRect) {
        subview.place(
            at: CGPoint(x: bounds.origin.x + rect.minX, y: bounds.origin.y + rect.minY),
            anchor: .topLeading,
            proposal: ProposedViewSize(width: rect.width, height: rect.height)
        )
    }
}

private struct SpreadGutter: View {
    var axis: SplitAxis
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let fill = Color(red: 0xEF / 255, green: 0xEC / 255, blue: 0xE5 / 255)
        let crease = Color(red: 0xDD / 255, green: 0xD7 / 255, blue: 0xCC / 255)
        ZStack {
            fill
            Rectangle()
                .fill(crease)
                .frame(
                    width: axis == .sideBySide ? 1 / max(displayScale, 1) : nil,
                    height: axis == .stacked ? 1 / max(displayScale, 1) : nil
                )
        }
        .ignoresSafeArea(edges: axis == .sideBySide ? .vertical : .horizontal)
        .accessibilityHidden(true)
    }
}
