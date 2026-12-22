import SwiftUI

enum DisplayPosture: Equatable, Sendable {
    case folded
    case unfolded(hingeGap: CGFloat, leftWidth: CGFloat, rightWidth: CGFloat)

    static let hingeGap: CGFloat = 24

    static func derive(
        size: CGSize,
        horizontalSizeClass: UserInterfaceSizeClass?,
        leftRatio: CGFloat = 0.5
    ) -> DisplayPosture {
        let wide = horizontalSizeClass == .regular || size.width > size.height
        return wide ? unfoldedLayout(size: size, leftRatio: leftRatio) : .folded
    }

    #if DEBUG
    static func derive(
        size: CGSize,
        horizontalSizeClass: UserInterfaceSizeClass?,
        leftRatio: CGFloat = 0.5,
        override: DisplayPostureOverride
    ) -> DisplayPosture {
        switch override {
        case .folded: return .folded
        case .unfolded: return unfoldedLayout(size: size, leftRatio: leftRatio)
        case .automatic:
            return derive(size: size, horizontalSizeClass: horizontalSizeClass, leftRatio: leftRatio)
        }
    }
    #endif

    static func unfoldedLayout(size: CGSize, leftRatio: CGFloat) -> DisplayPosture {
        let gap = hingeGap
        let usable = max(size.width - gap, 2)
        let ratio = min(max(leftRatio, 0.2), 0.8)
        let left = max((usable * ratio).rounded(.down), 1)
        return .unfolded(hingeGap: gap, leftWidth: left, rightWidth: max(usable - left, 1))
    }
}

#if DEBUG
enum DisplayPostureOverride: Equatable, Sendable {
    case automatic, folded, unfolded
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
