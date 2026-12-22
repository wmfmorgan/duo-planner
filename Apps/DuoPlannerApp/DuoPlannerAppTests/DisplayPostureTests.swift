import SwiftUI
import Testing
@testable import DuoPlannerApp

@Test func compactPortraitDerivesFolded() {
    let posture = DisplayPosture.derive(
        size: CGSize(width: 390, height: 844),
        horizontalSizeClass: .compact
    )
    #expect(posture == .folded)
}

@Test func wideGeometryDerivesUnfoldedWithHingeAndPositiveWidths() {
    let posture = DisplayPosture.derive(
        size: CGSize(width: 1024, height: 768),
        horizontalSizeClass: .regular
    )
    guard case .unfolded(let hingeGap, let leftWidth, let rightWidth) = posture else {
        Issue.record("Expected unfolded posture")
        return
    }
    #expect(hingeGap > 0)
    #expect(leftWidth > 0)
    #expect(rightWidth > 0)
    #expect(leftWidth + hingeGap + rightWidth == 1024)
}

@Test func landscapeAspectDerivesUnfoldedEvenWhenCompact() {
    let posture = DisplayPosture.derive(
        size: CGSize(width: 844, height: 390),
        horizontalSizeClass: .compact
    )
    guard case .unfolded(let hingeGap, let leftWidth, let rightWidth) = posture else {
        Issue.record("Expected unfolded posture")
        return
    }
    #expect(hingeGap > 0)
    #expect(leftWidth > 0)
    #expect(rightWidth > 0)
}

#if DEBUG
@Test func debugOverrideForcesFoldedAndUnfolded() {
    let size = CGSize(width: 1024, height: 768)
    #expect(DisplayPosture.derive(size: size, horizontalSizeClass: .regular, override: .folded) == .folded)

    let unfolded = DisplayPosture.derive(
        size: CGSize(width: 390, height: 844),
        horizontalSizeClass: .compact,
        override: .unfolded
    )
    guard case .unfolded(let hingeGap, let leftWidth, let rightWidth) = unfolded else {
        Issue.record("Expected debug unfold override")
        return
    }
    #expect(hingeGap > 0)
    #expect(leftWidth > 0)
    #expect(rightWidth > 0)
}
#endif
