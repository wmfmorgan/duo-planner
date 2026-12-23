import SwiftUI

enum SplitAxis: Equatable, Sendable {
    case sideBySide
    case stacked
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

    private static func normalizedBounds(_ contentBounds: CGRect) -> CGRect {
        CGRect(
            x: contentBounds.minX,
            y: contentBounds.minY,
            width: max(contentBounds.width, 0),
            height: max(contentBounds.height, 0)
        )
    }

    private static func buildSpreadLayout(
        in bounds: CGRect,
        axis: SplitAxis,
        gutterOrigin: CGFloat,
        gutterThickness: CGFloat,
        requirePositivePanes: Bool
    ) -> SpreadLayout? {
        let thickness = max(gutterThickness, 0)
        switch axis {
        case .sideBySide:
            let gutter = CGRect(
                x: gutterOrigin,
                y: bounds.minY,
                width: thickness,
                height: bounds.height
            ).intersection(bounds)
            let lead = gutter.minX - bounds.minX
            guard gutter.width > 0 || !requirePositivePanes else { return nil }
            let (first, remainder) = bounds.divided(atDistance: lead, from: .minXEdge)
            let (gutterRect, second) = remainder.divided(atDistance: gutter.width, from: .minXEdge)
            if requirePositivePanes {
                guard first.width > 0, second.width > 0, gutterRect.width > 0 else { return nil }
            }
            return SpreadLayout(axis: .sideBySide, first: first, gutter: gutterRect, second: second)
        case .stacked:
            let gutter = CGRect(
                x: bounds.minX,
                y: gutterOrigin,
                width: bounds.width,
                height: thickness
            ).intersection(bounds)
            let lead = gutter.minY - bounds.minY
            guard gutter.height > 0 || !requirePositivePanes else { return nil }
            let (first, remainder) = bounds.divided(atDistance: lead, from: .minYEdge)
            let (gutterRect, second) = remainder.divided(atDistance: gutter.height, from: .minYEdge)
            if requirePositivePanes {
                guard first.height > 0, second.height > 0, gutterRect.height > 0 else { return nil }
            }
            return SpreadLayout(axis: .stacked, first: first, gutter: gutterRect, second: second)
        }
    }

    private static func flatLayout(contentBounds: CGRect) -> SpreadLayout {
        let bounds = normalizedBounds(contentBounds)
        let gap = min(gutterMinimum, bounds.width)
        let usable = max(bounds.width - gap, 0)
        let firstWidth = usable / 2
        let gutterOrigin = bounds.minX + firstWidth
        return buildSpreadLayout(
            in: bounds,
            axis: .sideBySide,
            gutterOrigin: gutterOrigin,
            gutterThickness: gap,
            requirePositivePanes: false
        )!
    }

    private static func dividedLayout(contentBounds: CGRect, division: CGRect) -> SpreadLayout? {
        guard contentBounds.intersects(division) else { return nil }
        let bounds = normalizedBounds(contentBounds)
        if division.height > division.width {
            let gap = max(gutterMinimum, division.width)
            return buildSpreadLayout(
                in: bounds,
                axis: .sideBySide,
                gutterOrigin: division.midX - gap / 2,
                gutterThickness: gap,
                requirePositivePanes: true
            )
        }
        let gap = max(gutterMinimum, division.height)
        return buildSpreadLayout(
            in: bounds,
            axis: .stacked,
            gutterOrigin: division.midY - gap / 2,
            gutterThickness: gap,
            requirePositivePanes: true
        )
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
