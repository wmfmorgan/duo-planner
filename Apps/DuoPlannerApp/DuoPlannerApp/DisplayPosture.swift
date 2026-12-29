import SwiftUI

enum SplitAxis: Equatable, Sendable {
    case sideBySide
    case stacked
}

enum TodayPaneSlot: Equatable, Sendable {
    case header, first, second
}

struct SpreadLayout: Equatable, Sendable {
    var axis: SplitAxis
    var first: CGRect
    var gutter: CGRect
    var second: CGRect
}

enum DisplayPosture: Equatable, Sendable {
    case folded
    case unfolded(SpreadLayout)

    static let gutterMinimum: CGFloat = 24
    static let narrowPaneWidth: CGFloat = 320

    var isNarrowTwoPane: Bool {
        guard case .unfolded(let layout) = self else { return false }
        return layout.first.width < Self.narrowPaneWidth || layout.second.width < Self.narrowPaneWidth
    }

    func paneWidth(_ pane: TodayPaneSlot) -> CGFloat? {
        guard case .unfolded(let layout) = self else { return nil }
        switch pane {
        case .header, .first: return layout.first.width
        case .second: return layout.second.width
        }
    }

    static func derive(
        contentBounds: CGRect,
        horizontalSizeClass: UserInterfaceSizeClass?,
        division: CGRect?
    ) -> DisplayPosture {
        horizontalSizeClass == .regular
            ? .unfolded(spreadLayout(contentBounds: contentBounds, division: division))
            : .folded
    }

    #if DEBUG
    static func derive(
        contentBounds: CGRect,
        horizontalSizeClass: UserInterfaceSizeClass?,
        division: CGRect?,
        override: DisplayPostureOverride
    ) -> DisplayPosture {
        switch override {
        case .folded:
            return .folded
        case .unfolded:
            return .unfolded(spreadLayout(contentBounds: contentBounds, division: nil))
        case .verticalDivision:
            return .unfolded(
                spreadLayout(
                    contentBounds: contentBounds,
                    division: simulatedDivision(axis: .sideBySide, in: contentBounds)
                )
            )
        case .horizontalDivision:
            return .unfolded(
                spreadLayout(
                    contentBounds: contentBounds,
                    division: simulatedDivision(axis: .stacked, in: contentBounds)
                )
            )
        case .automatic:
            return derive(
                contentBounds: contentBounds,
                horizontalSizeClass: horizontalSizeClass,
                division: division
            )
        }
    }

    static func simulatedDivision(axis: SplitAxis, in bounds: CGRect) -> CGRect {
        switch axis {
        case .sideBySide:
            let width = max(bounds.width * 0.03, 1)
            let midX = bounds.minX + bounds.width * 0.4
            return CGRect(x: midX - width / 2, y: bounds.minY, width: width, height: bounds.height)
        case .stacked:
            let height = max(bounds.height * 0.03, 1)
            let midY = bounds.minY + bounds.height * 0.4
            return CGRect(x: bounds.minX, y: midY - height / 2, width: bounds.width, height: height)
        }
    }
    #endif

    static func spreadLayout(contentBounds: CGRect, division: CGRect?) -> SpreadLayout {
        if let division, let divided = dividedLayout(contentBounds: contentBounds, division: division) {
            return divided
        }
        return flatLayout(contentBounds: contentBounds)
    }

    private static func layoutFromSplit(
        bounds: CGRect,
        axis: SplitAxis,
        start: CGFloat,
        gap: CGFloat
    ) -> SpreadLayout {
        let edge: CGRectEdge = axis == .sideBySide ? .minXEdge : .minYEdge
        let (first, remainder) = bounds.divided(atDistance: start, from: edge)
        let (gutter, second) = remainder.divided(atDistance: gap, from: edge)
        return SpreadLayout(axis: axis, first: first, gutter: gutter, second: second)
    }

    private static func flatLayout(contentBounds: CGRect) -> SpreadLayout {
        let gap = min(gutterMinimum, contentBounds.width)
        let start = (contentBounds.width - gap) / 2
        return layoutFromSplit(bounds: contentBounds, axis: .sideBySide, start: start, gap: gap)
    }

    private static func dividedLayout(contentBounds: CGRect, division: CGRect) -> SpreadLayout? {
        guard contentBounds.intersects(division) else { return nil }
        let sideBySide = division.height > division.width
        let axis: SplitAxis = sideBySide ? .sideBySide : .stacked
        let gap = sideBySide ? max(gutterMinimum, division.width) : max(gutterMinimum, division.height)
        let length = sideBySide ? contentBounds.width : contentBounds.height
        let start = sideBySide
            ? division.midX - gap / 2 - contentBounds.minX
            : division.midY - gap / 2 - contentBounds.minY
        guard start > 0, start + gap < length else { return nil }
        return layoutFromSplit(bounds: contentBounds, axis: axis, start: start, gap: gap)
    }
}

#if DEBUG
enum DisplayPostureOverride: Equatable, Sendable {
    case automatic, folded, unfolded, verticalDivision, horizontalDivision
}
#endif

private struct DisplayPostureKey: EnvironmentKey {
    static let defaultValue: DisplayPosture = .folded
}

extension EnvironmentValues {
    var displayPosture: DisplayPosture {
        get { self[DisplayPostureKey.self] }
        set { self[DisplayPostureKey.self] = newValue }
    }
}
