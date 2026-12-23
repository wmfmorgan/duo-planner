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

    private static func flatLayout(contentBounds: CGRect) -> SpreadLayout {
        let bounds = CGRect(
            x: contentBounds.minX,
            y: contentBounds.minY,
            width: max(contentBounds.width, 0),
            height: max(contentBounds.height, 0)
        )
        let gap = min(gutterMinimum, bounds.width)
        let usable = max(bounds.width - gap, 0)
        let firstWidth = usable / 2
        let secondWidth = max(usable - firstWidth, 0)
        let first = CGRect(x: bounds.minX, y: bounds.minY, width: firstWidth, height: bounds.height)
        let gutter = CGRect(x: first.maxX, y: bounds.minY, width: gap, height: bounds.height)
        let second = CGRect(x: gutter.maxX, y: bounds.minY, width: secondWidth, height: bounds.height)
        return SpreadLayout(axis: .sideBySide, first: first, gutter: gutter, second: second)
    }

    private static func dividedLayout(contentBounds: CGRect, division: CGRect) -> SpreadLayout? {
        guard contentBounds.intersects(division) else { return nil }
        if division.height > division.width {
            let gap = max(gutterMinimum, division.width)
            let raw = CGRect(
                x: division.midX - gap / 2,
                y: contentBounds.minY,
                width: gap,
                height: contentBounds.height
            )
            let gutter = raw.intersection(contentBounds)
            let first = CGRect(
                x: contentBounds.minX,
                y: contentBounds.minY,
                width: gutter.minX - contentBounds.minX,
                height: contentBounds.height
            )
            let second = CGRect(
                x: gutter.maxX,
                y: contentBounds.minY,
                width: contentBounds.maxX - gutter.maxX,
                height: contentBounds.height
            )
            guard first.width > 0, second.width > 0, gutter.width > 0 else { return nil }
            return SpreadLayout(axis: .sideBySide, first: first, gutter: gutter, second: second)
        }
        let gap = max(gutterMinimum, division.height)
        let raw = CGRect(
            x: contentBounds.minX,
            y: division.midY - gap / 2,
            width: contentBounds.width,
            height: gap
        )
        let gutter = raw.intersection(contentBounds)
        let first = CGRect(
            x: contentBounds.minX,
            y: contentBounds.minY,
            width: contentBounds.width,
            height: gutter.minY - contentBounds.minY
        )
        let second = CGRect(
            x: contentBounds.minX,
            y: gutter.maxY,
            width: contentBounds.width,
            height: contentBounds.maxY - gutter.maxY
        )
        guard first.height > 0, second.height > 0, gutter.height > 0 else { return nil }
        return SpreadLayout(axis: .stacked, first: first, gutter: gutter, second: second)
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
