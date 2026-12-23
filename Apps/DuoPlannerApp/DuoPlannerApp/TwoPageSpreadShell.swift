import SwiftUI

struct TwoPageSpreadShell<Left: View, Right: View, Header: View>: View {
    @Environment(\.displayPosture) private var posture
    @ViewBuilder var header: () -> Header
    @ViewBuilder var left: () -> Left
    @ViewBuilder var right: () -> Right

    init(
        @ViewBuilder left: @escaping () -> Left,
        @ViewBuilder right: @escaping () -> Right
    ) where Header == EmptyView {
        header = { EmptyView() }
        self.left = left
        self.right = right
    }

    init(
        @ViewBuilder header: @escaping () -> Header,
        @ViewBuilder left: @escaping () -> Left,
        @ViewBuilder right: @escaping () -> Right
    ) {
        self.header = header
        self.left = left
        self.right = right
    }

    var body: some View {
        switch posture {
        case .folded:
            VStack(spacing: 0) {
                header()
                foldedPages
            }
        case .unfolded(let layout):
            SpreadPaneLayout(layout: layout) {
                header()
                    .clipped()
                pane(left())
                    .accessibilityIdentifier("spread-first")
                SpreadGutter(
                    axis: layout.axis,
                    ignoresTopSafeArea: Header.self == EmptyView.self
                )
                pane(right())
                    .accessibilityIdentifier("spread-second")
            }
        }
    }

    private var foldedPages: some View {
        TabView {
            left().tag(0)
            right().tag(1)
        }
        .tabViewStyle(.page(indexDisplayMode: .automatic))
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
        let hasHeader = subviews.count == 4
        guard hasHeader || subviews.count == 3 else { return }
        let firstIndex = hasHeader ? 1 : 0
        var placed = layout
        if hasHeader {
            let headerHeight = subviews[0].sizeThatFits(
                ProposedViewSize(width: layout.first.width, height: nil)
            ).height
            placed = layout.insetBelowHeader(headerHeight)
            let clippedHeaderHeight = min(max(headerHeight, 0), layout.first.height)
            place(
                subviews[0],
                rect: CGRect(
                    x: layout.first.minX,
                    y: layout.first.minY,
                    width: layout.first.width,
                    height: clippedHeaderHeight
                ),
                in: bounds
            )
        }
        place(subviews[firstIndex], rect: placed.first, in: bounds)
        place(subviews[firstIndex + 1], rect: placed.gutter, in: bounds)
        place(subviews[firstIndex + 2], rect: placed.second, in: bounds)
    }

    private func place(_ subview: LayoutSubview, rect: CGRect, in bounds: CGRect) {
        subview.place(
            at: CGPoint(x: bounds.origin.x + rect.minX, y: bounds.origin.y + rect.minY),
            anchor: .topLeading,
            proposal: ProposedViewSize(width: rect.width, height: rect.height)
        )
    }
}

private extension SpreadLayout {
    func insetBelowHeader(_ height: CGFloat) -> SpreadLayout {
        switch axis {
        case .sideBySide:
            SpreadLayout(
                axis: axis,
                first: first.insetTop(height),
                gutter: gutter.insetTop(height),
                second: second.insetTop(height)
            )
        case .stacked:
            SpreadLayout(
                axis: axis,
                first: first.insetTop(height),
                gutter: gutter,
                second: second
            )
        }
    }
}

private extension CGRect {
    func insetTop(_ height: CGFloat) -> CGRect {
        let delta = min(max(height, 0), self.height)
        return CGRect(x: minX, y: minY + delta, width: width, height: max(0, self.height - delta))
    }
}

private struct SpreadGutter: View {
    var axis: SplitAxis
    var ignoresTopSafeArea: Bool

    var body: some View {
        let fill = Color(red: 0xEF / 255, green: 0xEC / 255, blue: 0xE5 / 255)
        let crease = Color(red: 0xDD / 255, green: 0xD7 / 255, blue: 0xCC / 255)
        ZStack {
            fill
            Rectangle()
                .fill(crease)
                .frame(
                    width: axis == .sideBySide ? 1 : nil,
                    height: axis == .stacked ? 1 : nil
                )
        }
        .ignoresSafeArea(edges: gutterSafeAreaEdges)
        .accessibilityHidden(true)
    }

    private var gutterSafeAreaEdges: Edge.Set {
        if axis == .stacked { return .horizontal }
        return ignoresTopSafeArea ? .vertical : .bottom
    }
}
